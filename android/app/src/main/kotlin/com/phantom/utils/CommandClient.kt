package com.phantom.utils

import go.Seq
import io.nekohasekai.libbox.CommandClient as LibboxCommandClient
import io.nekohasekai.libbox.CommandClientHandler
import io.nekohasekai.libbox.CommandClientOptions
import io.nekohasekai.libbox.ConnectionEvents
import io.nekohasekai.libbox.Libbox
import io.nekohasekai.libbox.LogIterator
import io.nekohasekai.libbox.OutboundGroup
import io.nekohasekai.libbox.OutboundGroupItemIterator
import io.nekohasekai.libbox.OutboundGroupIterator
import io.nekohasekai.libbox.StatusMessage
import io.nekohasekai.libbox.StringIterator
import com.phantom.ktx.toList
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch
import kotlin.coroutines.coroutineContext

private const val MAX_CONNECT_ATTEMPTS = 240
private const val RETRY_DELAY_MS = 500L

open class CommandClient(
    private val scope: CoroutineScope,
    private val connectionType: ConnectionType,
    private val handler: Handler
) {

    enum class ConnectionType {
        Status, Groups, Log, ClashMode, GroupOnly
    }

    interface Handler {

        fun onConnected() {}
        fun onDisconnected() {}

        fun updateStatus(status: StatusMessage) {}

        fun clearLogs() {}
        fun appendLogs(message: List<String>) {}

        fun updateGroups(newGroups: MutableList<OutboundGroup>) {}

        fun initializeClashMode(modeList: List<String>, currentMode: String) {}
        fun updateClashMode(newMode: String) {}

    }


    private val lock = Any()
    private var commandClient: LibboxCommandClient? = null
    private var connectingClient: LibboxCommandClient? = null
    private var connectJob: Job? = null
    private val clientHandler = ClientHandler()

    private fun newOptions(): CommandClientOptions {
        val options = CommandClientOptions()
        when (connectionType) {
            ConnectionType.Status -> options.addCommand(Libbox.CommandStatus)
            ConnectionType.Groups -> options.addCommand(Libbox.CommandGroup)
            ConnectionType.Log -> options.addCommand(Libbox.CommandLog)
            ConnectionType.ClashMode -> options.addCommand(Libbox.CommandClashMode)
            ConnectionType.GroupOnly -> options.addCommand(Libbox.CommandGroup)
        }
        options.statusInterval = 1 * 1000 * 1000 * 1000
        return options
    }

    fun connect() {
        disconnect()
        synchronized(lock) {
            connectJob = scope.launch(Dispatchers.IO) {
                // 首次连接时 Flutter 可能早于原生 VPN 服务/CommandServer 就绪（例如还在等待
                // VPN 授权对话框），单次 connect() 会失败。此处重试，直到连接成功、被 disconnect() 取消
                // 或达到上限，否则 groups / stats 将收不到数据。
                val self = coroutineContext[Job]
                var attempt = 0
                while (isActive && attempt < MAX_CONNECT_ATTEMPTS) {
                    attempt++
                    val client = LibboxCommandClient(clientHandler, newOptions())
                    val registered = synchronized(lock) {
                        if (connectJob !== self) {
                            false
                        } else {
                            connectingClient = client
                            true
                        }
                    }
                    if (!registered) {
                        // disconnect() 已被调用，放弃本次连接
                        Seq.destroyRef(client.refnum)
                        return@launch
                    }
                    val connected = try {
                        client.connect()
                        true
                    } catch (_: Exception) {
                        false
                    }
                    val shouldDestroy = synchronized(lock) {
                        if (connectingClient !== client) {
                            true
                        } else {
                            connectingClient = null
                            if (connected && isActive) {
                                this@CommandClient.commandClient = client
                                connectJob = null
                                false
                            } else {
                                true
                            }
                        }
                    }
                    if (shouldDestroy) {
                        runCatching {
                            client.disconnect()
                        }
                        Seq.destroyRef(client.refnum)
                    }
                    if (!shouldDestroy) return@launch
                    // disconnect() 会取消本协程，delay() 随之抛出 CancellationException，无需额外判断
                    delay(RETRY_DELAY_MS)
                }
                synchronized(lock) {
                    if (connectJob === self) connectJob = null
                }
            }
        }
    }

    fun disconnect() {
        val pendingJob: Job?
        val inFlightClient: LibboxCommandClient?
        val activeClient: LibboxCommandClient?
        synchronized(lock) {
            pendingJob = connectJob
            connectJob = null
            inFlightClient = connectingClient
            connectingClient = null
            activeClient = commandClient
            commandClient = null
        }
        pendingJob?.cancel()
        // Signal Go's context cancellation immediately; the worker coroutine destroys refnum once connect() returns.
        inFlightClient?.let {
            runCatching {
                it.disconnect()
            }
        }
        activeClient?.apply {
            runCatching {
                disconnect()
            }
            Seq.destroyRef(refnum)
        }
    }

    private inner class ClientHandler : CommandClientHandler {

        override fun connected() {
            handler.onConnected()
        }

        override fun disconnected(message: String?) {
            handler.onDisconnected()
        }

        override fun writeGroups(message: OutboundGroupIterator?) {
            if (message == null) {
                return
            }
            val groups = mutableListOf<OutboundGroup>()
            while (message.hasNext()) {
                groups.add(message.next())
            }
            handler.updateGroups(groups)
        }

        override fun clearLogs() {
            handler.clearLogs()
        }

        override fun writeLogs(messageList: LogIterator?) {
            if (messageList == null) return
            val messages = mutableListOf<String>()
            while (messageList.hasNext()) {
                messages.add(messageList.next().message)
            }
            handler.appendLogs(messages)
        }

        override fun writeStatus(message: StatusMessage) {
            handler.updateStatus(message)
        }

        override fun initializeClashMode(modeList: StringIterator, currentMode: String) {
            handler.initializeClashMode(modeList.toList(), currentMode)
        }

        override fun updateClashMode(newMode: String) {
            handler.updateClashMode(newMode)
        }

        override fun setDefaultLogLevel(level: Int) {}

        override fun writeConnectionEvents(message: ConnectionEvents?) {}

        override fun writeOutbounds(message: OutboundGroupItemIterator?) {}
    }

}