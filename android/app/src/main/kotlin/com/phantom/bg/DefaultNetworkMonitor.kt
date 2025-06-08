package com.phantom.bg

import android.net.Network
import android.os.Build
import com.phantom.Application
import io.nekohasekai.libbox.InterfaceUpdateListener
import java.net.NetworkInterface
import kotlinx.coroutines.delay

object DefaultNetworkMonitor {
    private var defaultNetwork: Network? = null
    private var listener: InterfaceUpdateListener? = null

    suspend fun start() {
        DefaultNetworkListener.start(this) { network ->
            defaultNetwork = network
            checkDefaultInterfaceUpdate(network)
        }
        defaultNetwork = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            Application.connectivity.activeNetwork
        } else {
            DefaultNetworkListener.get()
        }
    }

    suspend fun stop() {
        DefaultNetworkListener.stop(this)
    }

    suspend fun require(): Network = defaultNetwork ?: DefaultNetworkListener.get()

    fun setListener(listener: InterfaceUpdateListener?) {
        this.listener = listener
        checkDefaultInterfaceUpdate(defaultNetwork)
    }

    private fun checkDefaultInterfaceUpdate(newNetwork: Network?) {
        val currentListener = listener ?: return
        if (newNetwork == null) {
            currentListener.updateDefaultInterface("", -1, false, false)
            return
        }

        val interfaceName = Application.connectivity.getLinkProperties(newNetwork)?.interfaceName ?: return
        repeat(10) {
            try {
                val interfaceIndex = NetworkInterface.getByName(interfaceName).index
                currentListener.updateDefaultInterface(interfaceName, interfaceIndex, false, false)
                return
            } catch (e: Exception) {
                Thread.sleep(100)
            }
        }
    }
}