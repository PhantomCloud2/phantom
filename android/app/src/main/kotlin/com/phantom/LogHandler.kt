package com.phantom

import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.EventChannel
import java.lang.ref.WeakReference

class LogHandler : FlutterPlugin {

    companion object {
        private const val SERVICE_LOGS = "com.phantom.app/service.logs"
    }

    private var logsChannel: EventChannel? = null
    private var eventSink: EventChannel.EventSink? = null
    private var activityRef: WeakReference<MainActivity>? = null

    override fun onAttachedToEngine(flutterPluginBinding: FlutterPlugin.FlutterPluginBinding) {
        logsChannel = EventChannel(flutterPluginBinding.binaryMessenger, SERVICE_LOGS).apply {
            setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    eventSink = events
                    val activity = MainActivity.instance
                    activityRef = WeakReference(activity)
                    events?.success(activity.logList)
                    activity.logCallback = { reset ->
                        if (reset) {
                            events?.success(null)
                        }
                        events?.success(activity.logList)
                    }
                }

                override fun onCancel(arguments: Any?) {
                    eventSink = null
                    activityRef?.get()?.logCallback = null
                    activityRef = null
                }
            })
        }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        logsChannel?.setStreamHandler(null)
        logsChannel = null
        eventSink = null
        activityRef?.get()?.logCallback = null
        activityRef = null
    }
}