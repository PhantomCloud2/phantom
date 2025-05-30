package com.phantom.bg

import android.content.pm.PackageManager
import android.os.Build
import android.os.Process
import androidx.annotation.RequiresApi
import com.phantom.Application
import io.nekohasekai.libbox.InterfaceUpdateListener
import io.nekohasekai.libbox.NetworkInterfaceIterator
import io.nekohasekai.libbox.PlatformInterface
import io.nekohasekai.libbox.StringIterator
import io.nekohasekai.libbox.TunOptions
import io.nekohasekai.libbox.WIFIState
import io.nekohasekai.libbox.NetworkInterface as LibboxNetworkInterface
import java.net.Inet6Address
import java.net.InetSocketAddress
import java.net.InterfaceAddress
import java.net.NetworkInterface

interface PlatformInterfaceWrapper : PlatformInterface {

    override fun usePlatformAutoDetectInterfaceControl() = true

    override fun autoDetectInterfaceControl(fd: Int) {}

    override fun openTun(options: TunOptions): Int = error("invalid argument")

    override fun useProcFS() = Build.VERSION.SDK_INT < Build.VERSION_CODES.Q

    @RequiresApi(Build.VERSION_CODES.Q)
    override fun findConnectionOwner(
        ipProtocol: Int,
        sourceAddress: String,
        sourcePort: Int,
        destinationAddress: String,
        destinationPort: Int
    ): Int {
        val uid = Application.connectivity.getConnectionOwnerUid(
            ipProtocol,
            InetSocketAddress(sourceAddress, sourcePort),
            InetSocketAddress(destinationAddress, destinationPort)
        )
        return uid.takeIf { it != Process.INVALID_UID } ?: error("android: connection owner not found")
    }

    override fun packageNameByUid(uid: Int): String =
        Application.packageManager.getPackagesForUid(uid)?.firstOrNull() ?: error("android: package not found")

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

    override fun usePlatformDefaultInterfaceMonitor() = true

    override fun startDefaultInterfaceMonitor(listener: InterfaceUpdateListener) {
        DefaultNetworkMonitor.setListener(listener)
    }

    override fun closeDefaultInterfaceMonitor(listener: InterfaceUpdateListener) {
        DefaultNetworkMonitor.setListener(null)
    }

    override fun usePlatformInterfaceGetter() = Build.VERSION.SDK_INT >= Build.VERSION_CODES.R

    override fun getInterfaces(): NetworkInterfaceIterator = InterfaceArray(NetworkInterface.getNetworkInterfaces())

    override fun underNetworkExtension() = false
    
    override fun includeAllNetworks() = false

    override fun clearDNSCache() {}

    override fun readWIFIState(): WIFIState? = null

    private class InterfaceArray(private val iterator: java.util.Enumeration<NetworkInterface>) : NetworkInterfaceIterator {
        override fun hasNext() = iterator.hasMoreElements()

        override fun next() = iterator.nextElement().let { element ->
            LibboxNetworkInterface().apply {
                name = element.name
                index = element.index
                runCatching { mtu = element.mtu }
                addresses = StringArray(element.interfaceAddresses.map { it.toPrefix() }.iterator())
            }
        }

        private fun InterfaceAddress.toPrefix(): String =
            if (address is Inet6Address) "${Inet6Address.getByAddress(address.address).hostAddress}/$networkPrefixLength"
            else "${address.hostAddress}/$networkPrefixLength"
    }

    private class StringArray(private val iterator: Iterator<String>) : StringIterator {
        override fun hasNext() = iterator.hasNext()
        override fun next() = iterator.next()
    }
}