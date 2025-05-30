package com.phantom

import android.util.Log
import androidx.lifecycle.Observer
import com.phantom.constant.Alert
import com.phantom.constant.Status
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.JSONMethodCodec

class EventHandler : FlutterPlugin {

    companion object {
        const val SERVICE_STATUS = "com.phantom.app/service.status"
        const val SERVICE_ALERTS = "com.phantom.app/service.alerts"
    }

    private var statusChannel: EventChannel? = null
    private var alertsChannel: EventChannel? = null

    private var statusObserver: Observer<Status>? = null
    private var alertsObserver: Observer<ServiceEvent?>? = null

    override fun onAttachedToEngine(flutterPluginBinding: FlutterPlugin.FlutterPluginBinding) {
        setupStatusChannel(flutterPluginBinding)
        setupAlertsChannel(flutterPluginBinding)
    }

    private fun setupStatusChannel(flutterPluginBinding: FlutterPlugin.FlutterPluginBinding) {
        statusChannel = EventChannel(flutterPluginBinding.binaryMessenger, SERVICE_STATUS, JSONMethodCodec.INSTANCE)
        statusChannel?.setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                statusObserver = Observer { status ->
                    events?.success(mapOf("status" to status.name))
                }
                MainActivity.instance.serviceStatus.observeForever(statusObserver!!)
            }

            override fun onCancel(arguments: Any?) {
                statusObserver?.let { MainActivity.instance.serviceStatus.removeObserver(it) }
            }
        })
    }

    private fun setupAlertsChannel(flutterPluginBinding: FlutterPlugin.FlutterPluginBinding) {
        alertsChannel = EventChannel(flutterPluginBinding.binaryMessenger, SERVICE_ALERTS, JSONMethodCodec.INSTANCE)
        alertsChannel?.setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                alertsObserver = Observer { event ->
                    event?.let {
                        val map = mutableMapOf<String, String>()
                        map["status"] = it.status.name
                        it.alert?.let { alert -> map["alert"] = alert.name }
                        it.message?.let { message -> map["message"] = message }
                        events?.success(map)
                    }
                }
                MainActivity.instance.serviceAlerts.observeForever(alertsObserver!!)
            }

            override fun onCancel(arguments: Any?) {
                alertsObserver?.let { MainActivity.instance.serviceAlerts.removeObserver(it) }
            }
        })
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        statusObserver?.let { MainActivity.instance.serviceStatus.removeObserver(it) }
        statusChannel?.setStreamHandler(null)
        alertsObserver?.let { MainActivity.instance.serviceAlerts.removeObserver(it) }
        alertsChannel?.setStreamHandler(null)
    }
}

data class ServiceEvent(val status: Status, val alert: Alert? = null, val message: String? = null)