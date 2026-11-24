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
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch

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

    fun connect() {
        disconnect()
        val options = CommandClientOptions()
        when (connectionType) {
            ConnectionType.Status -> options.addCommand(Libbox.CommandStatus)
            ConnectionType.Groups -> options.addCommand(Libbox.CommandGroup)
            ConnectionType.Log -> options.addCommand(Libbox.CommandLog)
            ConnectionType.ClashMode -> options.addCommand(Libbox.CommandClashMode)
            ConnectionType.GroupOnly -> options.addCommand(Libbox.CommandGroup)
        }
        options.statusInterval = 1 * 1000 * 1000 * 1000
        val client = LibboxCommandClient(clientHandler, options)
        synchronized(lock) {
            connectingClient = client
            connectJob = scope.launch(Dispatchers.IO) {
                val connected = try {
                    // v1.14.4 LibboxCommandClient.connect() internally handles retry dial attempts.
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
                        connectJob = null
                        if (connected && isActive) {
                            this@CommandClient.commandClient = client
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