package com.phantom.bg

import android.util.Log
import com.phantom.Settings
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.PackageManager.NameNotFoundException
import android.net.ProxyInfo
import android.net.VpnService
import android.os.Build
import android.os.IBinder
import android.os.Process
import com.phantom.Application
import com.phantom.ktx.toIpPrefix
import io.nekohasekai.libbox.ConnectionOwner
import io.nekohasekai.libbox.Notification
import io.nekohasekai.libbox.TunOptions
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.withContext
import java.net.InetSocketAddress

class VPNService : VpnService(), PlatformInterfaceWrapper {
    private val service = BoxService(this, this)

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int) =
        service.onStartCommand()

    override fun onBind(intent: Intent): IBinder {
        val binder = super.onBind(intent)
        if (binder != null) {
            return binder
        }
        return service.onBind()
    }

    override fun onDestroy() {
        service.onDestroy()
    }

    override fun onRevoke() {
        runBlocking {
            withContext(Dispatchers.Main) {
                service.onRevoke()
            }
        }
    }

    override fun autoDetectInterfaceControl(fd: Int) {
        protect(fd)
    }

    var systemProxyAvailable = false
    var systemProxyEnabled = false

    // findConnectionOwner 实现
    override fun findConnectionOwner(
        ipProtocol: Int,
        sourceAddress: String,
        sourcePort: Int,
        destinationAddress: String,
        destinationPort: Int
    ): ConnectionOwner {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            try {
                val uid = Application.connectivity.getConnectionOwnerUid(
                    ipProtocol,
                    InetSocketAddress(sourceAddress, sourcePort),
                    InetSocketAddress(destinationAddress, destinationPort)
                )
                if (uid != Process.INVALID_UID) {
                    val owner = ConnectionOwner()
                    owner.userId = uid
                    runCatching {
                        val packages = Application.packageManager.getPackagesForUid(uid)
                        if (!packages.isNullOrEmpty()) owner.androidPackageName = packages[0]
                    }
                    owner
                } else error("android: connection owner not found")
            } catch (e: Exception) {
                error("android: connection owner not found")
            }
        } else {
            error("android: findConnectionOwner requires API 29+")
        }
    }

    // packageNameByUid
    override fun packageNameByUid(uid: Int): String =
        Application.packageManager.getPackagesForUid(uid)?.firstOrNull()
            ?: error("android: package not found")

    // uidByPackageName
    @Suppress("DEPRECATION")
    override fun uidByPackageName(packageName: String): Int = try {
        when {
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU ->
                Application.packageManager.getPackageUid(packageName, PackageManager.PackageInfoFlags.of(0))
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.N ->
                Application.packageManager.getPackageUid(packageName, 0)
            else ->
                Application.packageManager.getApplicationInfo(packageName, 0).uid
        }
    } catch (e: PackageManager.NameNotFoundException) {
        error("android: package not found")
    }

    override fun sendNotification(notification: Notification?) {
        
    }

    private fun addIncludePackage(builder: Builder, packageName: String) {
        if (packageName == this.packageName) {
            Log.d("VpnService","Cannot include myself: $packageName")
            return
        }
        try {
            Log.d("VpnService","Including $packageName")
            builder.addAllowedApplication(packageName)
        } catch (_: NameNotFoundException) {
        }
    }

    private fun addExcludePackage(builder: Builder, packageName: String) {
        try {
            Log.d("VpnService","Excluding $packageName")
            builder.addDisallowedApplication(packageName)
        } catch (_: NameNotFoundException) {
        }
    }

    override fun openTun(options: TunOptions): Int {
        // Do NOT close the previous PFD here - Go already closed the underlying fd
        // on the Go side before calling openTun() again. Calling close() here
        // would double-close the fd and crash the process.
        // Retry loop for VPN permission: on some devices prepare() from a Go native
        // thread can transiently fail; mirror hiddify-app behavior.
        var hasPermission = false
        for (i in 0 until 20) {
            if (prepare(this) == null) {
                hasPermission = true
                break
            }
            Thread.sleep(50)
        }
        if (!hasPermission) error("android: missing vpn permission")

        val builder = Builder()
            .setSession("Phantom")
            .setMtu(options.mtu)

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            builder.setMetered(false)
        }

        val inet4Address = options.inet4Address
        while (inet4Address.hasNext()) {
            val address = inet4Address.next()
            builder.addAddress(address.address(), address.prefix())
        }

        val inet6Address = options.inet6Address
        while (inet6Address.hasNext()) {
            val address = inet6Address.next()
            builder.addAddress(address.address(), address.prefix())
        }

        if (options.autoRoute) {
            // 修复：获取 DNS 服务器地址
            try {
                val dnsAddress = options.dnsServerAddress
                builder.addDnsServer(dnsAddress.value)
            } catch (e: Exception) {
                // 如果无法获取 DNS 地址，使用默认值
                builder.addDnsServer("8.8.8.8")
            }

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                val inet4RouteAddress = options.inet4RouteAddress
                if (inet4RouteAddress.hasNext()) {
                    while (inet4RouteAddress.hasNext()) {
                        builder.addRoute(inet4RouteAddress.next().toIpPrefix())
                    }
                } else {
                    builder.addRoute("0.0.0.0", 0)
                }

                val inet6RouteAddress = options.inet6RouteAddress
                if (inet6RouteAddress.hasNext()) {
                    while (inet6RouteAddress.hasNext()) {
                        builder.addRoute(inet6RouteAddress.next().toIpPrefix())
                    }
                } else {
                    builder.addRoute("::", 0)
                }

                val inet4RouteExcludeAddress = options.inet4RouteExcludeAddress
                while (inet4RouteExcludeAddress.hasNext()) {
                    builder.excludeRoute(inet4RouteExcludeAddress.next().toIpPrefix())
                }

                val inet6RouteExcludeAddress = options.inet6RouteExcludeAddress
                while (inet6RouteExcludeAddress.hasNext()) {
                    builder.excludeRoute(inet6RouteExcludeAddress.next().toIpPrefix())
                }
            } else {
                val inet4RouteAddress = options.inet4RouteRange
                if (inet4RouteAddress.hasNext()) {
                    while (inet4RouteAddress.hasNext()) {
                        val address = inet4RouteAddress.next()
                        builder.addRoute(address.address(), address.prefix())
                    }
                }

                val inet6RouteAddress = options.inet6RouteRange
                if (inet6RouteAddress.hasNext()) {
                    while (inet6RouteAddress.hasNext()) {
                        val address = inet6RouteAddress.next()
                        builder.addRoute(address.address(), address.prefix())
                    }
                }
            }

            val includePackage = options.includePackage
            if (includePackage.hasNext()) {
                while (includePackage.hasNext()) {
                    addIncludePackage(builder, includePackage.next())
                }
            }
            val excludePackage = options.excludePackage
            if (excludePackage.hasNext()) {
                while (excludePackage.hasNext()) {
                    addExcludePackage(builder, excludePackage.next())
                }
            }
        }

        if (options.isHTTPProxyEnabled && Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            systemProxyAvailable = true
            systemProxyEnabled = Settings.systemProxyEnabled
            if (systemProxyEnabled) builder.setHttpProxy(
                ProxyInfo.buildDirectProxy(
                    options.httpProxyServer, options.httpProxyServerPort
                )
            )
        } else {
            systemProxyAvailable = false
            systemProxyEnabled = false
        }

        val pfd =
            builder.establish() ?: error("android: the application is not prepared or is revoked")
        service.fileDescriptor = pfd
        return pfd.fd
    }
}