package com.phantom

import com.google.gson.Gson
import com.phantom.utils.CommandClient
import com.phantom.utils.ParsedOutboundGroup
import io.flutter.Log
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.EventChannel
import io.nekohasekai.libbox.OutboundGroup
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

class ActiveGroupsChannel(private val scope: CoroutineScope) : FlutterPlugin, CommandClient.Handler {
    companion object {
        const val CHANNEL = "com.phantom.app/active-groups"
        val gson: Gson by lazy { Gson() }
    }

    private val client = CommandClient(scope, CommandClient.ConnectionType.GroupOnly, this)
    private var channel: EventChannel? = null
    private var event: EventChannel.EventSink? = null

    override fun updateGroups(newGroups: MutableList<OutboundGroup>) {
        scope.launch(Dispatchers.Default) {
            val payload = gson.toJson(newGroups.map { ParsedOutboundGroup.fromOutbound(it) })
            withContext(Dispatchers.Main) {
                event?.success(payload)
            }
        }
    }

    override fun onAttachedToEngine(flutterPluginBinding: FlutterPlugin.FlutterPluginBinding) {
        channel = EventChannel(flutterPluginBinding.binaryMessenger, CHANNEL).apply {
            setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    event = events
                    client.connect()
                }

                override fun onCancel(arguments: Any?) {
                    event = null
                    client.disconnect()
                }
            })
        }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        event = null
        client.disconnect()
        channel?.setStreamHandler(null)
        channel = null
    }
}