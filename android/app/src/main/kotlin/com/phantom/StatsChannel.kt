package com.phantom

import android.util.Log
import com.phantom.utils.CommandClient
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.JSONMethodCodec
import io.nekohasekai.libbox.StatusMessage
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

class StatsChannel(private val scope: CoroutineScope) : FlutterPlugin, CommandClient.Handler {
    companion object {
        private const val STATS_CHANNEL = "com.phantom.app/stats"
    }

    private val commandClient = CommandClient(scope, CommandClient.ConnectionType.Status, this)
    private var statsChannel: EventChannel? = null
    private var statsEvent: EventChannel.EventSink? = null

    override fun updateStatus(status: StatusMessage) {
        scope.launch {
            val map = mapOf(
                "connections-in" to status.connectionsIn,
                "connections-out" to status.connectionsOut,
                "uplink" to status.uplink,
                "downlink" to status.downlink,
                "uplink-total" to status.uplinkTotal,
                "downlink-total" to status.downlinkTotal
            )
            withContext(Dispatchers.Main) {
                statsEvent?.success(map)
            }
        }
    }

    override fun onAttachedToEngine(flutterPluginBinding: FlutterPlugin.FlutterPluginBinding) {
        statsChannel = EventChannel(
            flutterPluginBinding.binaryMessenger,
            STATS_CHANNEL,
            JSONMethodCodec.INSTANCE
        ).apply {
            setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    statsEvent = events
                    commandClient.connect()
                }

                override fun onCancel(arguments: Any?) {
                    statsEvent = null
                    commandClient.disconnect()
                }
            })
        }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        statsEvent = null
        commandClient.disconnect()
        statsChannel?.setStreamHandler(null)
        statsChannel = null
    }
}