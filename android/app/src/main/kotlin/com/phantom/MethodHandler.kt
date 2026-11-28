package com.phantom

import com.phantom.bg.BoxService
import com.phantom.constant.Status
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.nekohasekai.libbox.Libbox
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

class MethodHandler(private val scope: CoroutineScope) :
        FlutterPlugin, MethodChannel.MethodCallHandler {
    private var channel: MethodChannel? = null

    companion object {
        const val CHANNEL_NAME = "com.phantom.app/method"

        enum class Trigger(val method: String) {
            SETUP("setup"),
            START("start"),
            STOP("stop"),
            RESTART("restart"),
            SELECT_OUTBOUND("select_outbound"),
            URL_TEST("url_test"),
            CLEAR_LOGS("clear_logs"),
        }
    }

    override fun onAttachedToEngine(flutterPluginBinding: FlutterPlugin.FlutterPluginBinding) {
        channel =
                MethodChannel(flutterPluginBinding.binaryMessenger, CHANNEL_NAME).apply {
                    setMethodCallHandler(this@MethodHandler)
                }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel?.setMethodCallHandler(null)
        channel = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            Trigger.SETUP.method -> handleSetup(result)
            Trigger.START.method -> handleStart(call, result)
            Trigger.STOP.method -> handleStop(result)
            Trigger.RESTART.method -> handleRestart(call, result)
            Trigger.SELECT_OUTBOUND.method -> handleSelectOutbound(call, result)
            Trigger.URL_TEST.method -> handleUrlTest(call, result)
            Trigger.CLEAR_LOGS.method -> handleClearLogs(result)
            else -> result.notImplemented()
        }
    }

    private fun handleSetup(result: MethodChannel.Result) {
        scope.launch { result.success(true) }
    }

    private fun handleStart(call: MethodCall, result: MethodChannel.Result) {
        scope.launch {
            try {
                val args = call.arguments as? Map<*, *> ?: emptyMap<String, Any>()
                Settings.activeConfig = args["config"] as? String ?: ""
                Settings.activeProfileName = args["name"] as? String ?: ""
                // 未传入时必须清空，避免沿用上一次（可能是其他账号）的残留心跳参数
                Settings.heartbeatUrl = args["heartbeat_url"] as? String ?: ""
                Settings.heartbeatToken = args["heartbeat_token"] as? String ?: ""
                Settings.heartbeatMachineId = args["heartbeat_machine_id"] as? String ?: ""
                Settings.heartbeatInterval = (args["heartbeat_interval"] as? Number)?.toInt() ?: 900
                val mainActivity = MainActivity.instance
                if (mainActivity.serviceStatus.value != Status.Started) {
                    mainActivity.startService()
                }
                result.success(true)
            } catch (e: Exception) {
                result.error("START_ERROR", e.message, null)
            }
        }
    }

    private fun handleStop(result: MethodChannel.Result) {
        scope.launch {
            try {
                val mainActivity = MainActivity.instance
                if (mainActivity.serviceStatus.value == Status.Started) {
                    BoxService.stop()
                }
                result.success(true)
            } catch (e: Exception) {
                result.error("STOP_ERROR", e.message, null)
            }
        }
    }

    private fun handleRestart(call: MethodCall, result: MethodChannel.Result) {
        scope.launch {
            try {
                val args = call.arguments as? Map<*, *> ?: emptyMap<String, Any>()
                Settings.activeConfig = args["config"] as? String ?: ""
                Settings.activeProfileName = args["name"] as? String ?: ""
                // 仅在显式传入心跳参数时更新，保留原地热重载期间原有的设备心跳配置
                if (args.containsKey("heartbeat_url")) {
                    Settings.heartbeatUrl = args["heartbeat_url"] as? String ?: ""
                }
                if (args.containsKey("heartbeat_token")) {
                    Settings.heartbeatToken = args["heartbeat_token"] as? String ?: ""
                }
                if (args.containsKey("heartbeat_machine_id")) {
                    Settings.heartbeatMachineId = args["heartbeat_machine_id"] as? String ?: ""
                }
                if (args.containsKey("heartbeat_interval")) {
                    Settings.heartbeatInterval =
                            (args["heartbeat_interval"] as? Number)?.toInt() ?: 900
                }
                if (MainActivity.isInstanceReady() &&
                    MainActivity.instance.serviceStatus.value == Status.Started
                ) {
                    withContext(Dispatchers.IO) {
                        Libbox.newStandaloneCommandClient().serviceReload()
                    }
                }
                result.success(true)
            } catch (e: Exception) {
                result.error("RESTART_ERROR", e.message, null)
            }
        }
    }

    private fun handleSelectOutbound(call: MethodCall, result: MethodChannel.Result) {
        scope.launch {
            try {
                val args = call.arguments as? Map<*, *> ?: emptyMap<String, Any>()
                withContext(Dispatchers.IO) {
                    Libbox.newStandaloneCommandClient()
                            .selectOutbound(
                                    args["groupTag"] as String,
                                    args["outboundTag"] as String
                            )
                }
                result.success(true)
            } catch (e: Exception) {
                result.error("SELECT_OUTBOUND_ERROR", e.message, null)
            }
        }
    }

    private fun handleUrlTest(call: MethodCall, result: MethodChannel.Result) {
        scope.launch {
            try {
                val args = call.arguments as? Map<*, *> ?: emptyMap<String, Any>()
                withContext(Dispatchers.IO) {
                    Libbox.newStandaloneCommandClient().urlTest(args["groupTag"] as String)
                }
                result.success(true)
            } catch (e: Exception) {
                result.error("URL_TEST_ERROR", e.message, null)
            }
        }
    }

    private fun handleClearLogs(result: MethodChannel.Result) {
        scope.launch {
            try {
                MainActivity.instance.onServiceResetLogs(mutableListOf())
                result.success(true)
            } catch (e: Exception) {
                result.error("CLEAR_LOGS_ERROR", e.message, null)
            }
        }
    }
}
