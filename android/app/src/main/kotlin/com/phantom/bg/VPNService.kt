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
import com.phantom.R
import com.phantom.ktx.toIpPrefix
import com.phantom.ktx.toStringIterator
import io.nekohasekai.libbox.ConnectionOwner
import io.nekohasekai.libbox.Notification
import io.nekohasekai.libbox.TunOptions
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.withContext
import kotlinx.coroutines.withTimeoutOrNull
import java.net.HttpURLConnection
import java.net.InetSocketAddress
import java.net.URL

class VPNService : VpnService(), PlatformInterfaceWrapper {
    companion object {
        private val DEFAULT_HTTP_PROXY_BYPASS = listOf(
            "localhost",
            "127.0.0.1",
            "*.local",
            "10.*",
            "169.254.*",
            "172.16.*",
            "172.17.*",
            "172.18.*",
            "172.19.*",
            "172.20.*",
            "172.21.*",
            "172.22.*",
            "172.23.*",
            "172.24.*",
            "172.25.*",
            "172.26.*",
            "172.27.*",
            "172.28.*",
            "172.29.*",
            "172.30.*",
            "172.31.*",
            "192.168.*"
        )
    }

    private val service = BoxService(this, this)
    private var heartbeatJob: Job? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        return service.onStartCommand()
    }

    override fun onBind(intent: Intent): IBinder {
        val binder = super.onBind(intent)
        if (binder != null) {
            return binder
        }
        return service.onBind()
    }

    override fun onDestroy() {
        onTunnelStopping()
        service.onDestroy()
    }

    override fun onRevoke() {
        onTunnelStopping()
        runBlocking {
            withContext(Dispatchers.Main) {
                service.onRevoke()
            }
        }
    }

    fun startHeartbeat() {
        stopHeartbeat()
        val url = Settings.heartbeatUrl
        val mid = Settings.heartbeatMachineId
        val token = Settings.heartbeatToken
        val interval = Settings.heartbeatInterval.coerceAtLeast(30)

        if (url.isEmpty() || mid.isEmpty()) return

        heartbeatJob = CoroutineScope(Dispatchers.IO).launch {
            while (isActive) {
                delay(interval * 1000L)
                if (!isActive) break

                for (attempt in 1..3) {
                    if (!isActive) break
                    var shouldRetry = false
                    var conn: HttpURLConnection? = null
                    try {
                        conn = URL(url).openConnection() as HttpURLConnection
                        conn.requestMethod = "POST"
                        conn.setRequestProperty("Content-Type", "application/json")
                        if (token.isNotEmpty()) {
                            conn.setRequestProperty("Authorization", token)
                        }
                        conn.doOutput = true
                        conn.connectTimeout = 8000
                        conn.readTimeout = 8000
                        conn.outputStream.use { os ->
                            os.write("""{"m":"$mid"}""".toByteArray(Charsets.UTF_8))
                        }
                        val code = conn.responseCode

                        if (code in 200..299) {
                            Log.d("VPNService", "Heartbeat succeeded (attempt $attempt)")
                            break
                        } else if (code == 401 || code == 403) {
                            Log.w("VPNService", "Heartbeat auth expired (HTTP $code), aborting retry")
                            break
                        } else {
                            Log.w("VPNService", "Heartbeat attempt $attempt non-2xx: HTTP $code")
                            shouldRetry = true
                        }
                    } catch (e: CancellationException) {
                        throw e
                    } catch (e: Exception) {
                        Log.w("VPNService", "Heartbeat attempt $attempt failed: ${e.message}")
                        shouldRetry = true
                    } finally {
                        conn?.disconnect()
                    }

                    if (shouldRetry && attempt < 3 && isActive) {
                        delay(attempt * 2000L)
                    }
                }
            }
        }
    }

    fun stopHeartbeat() {
        heartbeatJob?.cancel()
        heartbeatJob = null
    }

    fun onTunnelStopping() {
        stopHeartbeat()
        sendDisconnect()
    }

    private fun sendDisconnect() {
        val url = Settings.heartbeatUrl
        val mid = Settings.heartbeatMachineId
        val token = Settings.heartbeatToken

        if (url.isEmpty() || mid.isEmpty()) return
        // 立即清空，防止 stopService 与 onDestroy 重复触发
        Settings.heartbeatUrl = ""
        Settings.heartbeatMachineId = ""
        Settings.heartbeatToken = ""

        try {
            runBlocking {
                withTimeoutOrNull(2000L) {
                    withContext(Dispatchers.IO) {
                        try {
                            if (!url.endsWith("/heartbeat")) return@withContext
                            val disconnectUrl = url.removeSuffix("/heartbeat") + "/disconnect"
                            val conn = URL(disconnectUrl).openConnection() as HttpURLConnection
                            conn.requestMethod = "POST"
                            conn.setRequestProperty("Content-Type", "application/json")
                            if (token.isNotEmpty()) {
                                conn.setRequestProperty("Authorization", token)
                            }
                            conn.doOutput = true
                            conn.connectTimeout = 1500
                            conn.readTimeout = 1500
                            conn.outputStream.use { os ->
                                os.write("""{"machine_id":"$mid"}""".toByteArray(Charsets.UTF_8))
                            }
                            conn.responseCode
                            conn.disconnect()
                        } catch (e: Exception) {
                            Log.w("VPNService", "Disconnect notify failed: ${e.message}")
                        }
                    }
                }
            }
        } catch (e: Exception) {
            Log.w("VPNService", "Disconnect runBlocking failed: ${e.message}")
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
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            try {
                val uid = Application.connectivity.getConnectionOwnerUid(
                    ipProtocol,
                    InetSocketAddress(sourceAddress, sourcePort),
                    InetSocketAddress(destinationAddress, destinationPort)
                )
                if (uid != Process.INVALID_UID) {
                    val owner = ConnectionOwner()
                    owner.userId = uid
                    val packages = Application.packageManager.getPackagesForUid(uid)
                    if (!packages.isNullOrEmpty()) {
                        owner.setAndroidPackageNames(packages.toList().toStringIterator())
                    }
                    return owner
                }
            } catch (_: Exception) {}
        }
        error("android: connection owner not found")
    }

    override fun sendNotification(notification: io.nekohasekai.libbox.Notification) {
        
    }

    private fun addIncludePackage(builder: Builder, packageName: String) {
        try {
            Log.d("VpnService", "Including $packageName")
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
        // libbox dups the returned fd (libbox/service.go) and never closes Android's ParcelFileDescriptor.
        // Close any stale PFD right before replacing it so service reload does not leak file descriptors.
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
            .setSession(getString(R.string.app_name))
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
                val dnsServers = options.dnsServerAddress
                var hasDns = false
                while (dnsServers.hasNext()) {
                    val addr = dnsServers.next()
                    if (addr.isNotEmpty()) {
                        builder.addDnsServer(addr)
                        hasDns = true
                    }
                }
                if (!hasDns) {
                    builder.addDnsServer("8.8.8.8")
                }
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
            val excludePackage = options.excludePackage
            val preferExclude = Settings.perAppProxyEnabled &&
                Settings.getEffectivePerAppProxyMode() == Settings.PER_APP_PROXY_MODE_EXCLUDE
            if (preferExclude) {
                while (excludePackage.hasNext()) {
                    addExcludePackage(builder, excludePackage.next())
                }
            } else if (includePackage.hasNext()) {
                while (includePackage.hasNext()) {
                    addIncludePackage(builder, includePackage.next())
                }
            } else if (excludePackage.hasNext()) {
                while (excludePackage.hasNext()) {
                    addExcludePackage(builder, excludePackage.next())
                }
            }
        }

        if (options.isHTTPProxyEnabled && Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            systemProxyAvailable = true
            systemProxyEnabled = Settings.systemProxyEnabled
            if (systemProxyEnabled) {
                val bypassList = buildList {
                    val bypassIterator = options.httpProxyBypassDomain
                    while (bypassIterator.hasNext()) {
                        val domain = bypassIterator.next().trim()
                        if (domain.isNotEmpty() && !domain.contains(':') && !domain.contains('/')) {
                            add(domain)
                        }
                    }
                }.ifEmpty { DEFAULT_HTTP_PROXY_BYPASS }
                builder.setHttpProxy(
                    ProxyInfo.buildDirectProxy(
                        options.httpProxyServer,
                        options.httpProxyServerPort,
                        bypassList
                    )
                )
            }
        } else {
            systemProxyAvailable = false
            systemProxyEnabled = false
        }

        val pfd =
            builder.establish() ?: error("android: the application is not prepared or is revoked")
        runCatching { service.fileDescriptor?.close() }
        service.fileDescriptor = pfd
        return pfd.fd
    }
}