package com.phantom

import android.Manifest
import android.annotation.SuppressLint
import android.app.Activity
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.drawable.BitmapDrawable
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.util.LruCache
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import com.phantom.Application.Companion.packageManager
import com.phantom.bg.BoxService
import com.phantom.constant.Status
import com.phantom.utils.InstalledPackageQuery
import com.phantom.utils.PerAppProxyScanner
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.PluginRegistry
import io.flutter.plugin.common.StandardMethodCodec
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.cancel
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.launch
import kotlinx.coroutines.sync.Semaphore
import kotlinx.coroutines.sync.withPermit
import java.io.ByteArrayOutputStream

class PlatformSettingsHandler : FlutterPlugin, MethodChannel.MethodCallHandler, ActivityAware,
    PluginRegistry.ActivityResultListener, PluginRegistry.RequestPermissionsResultListener {
    private var channel: MethodChannel? = null
    private var scanProgressChannel: EventChannel? = null
    @Volatile
    private var scanProgressSink: EventChannel.EventSink? = null
    private var activity: Activity? = null
    private var activityBinding: ActivityPluginBinding? = null
    private var ignoreRequestResult: MethodChannel.Result? = null
    private var installedAppsPermissionResult: MethodChannel.Result? = null
    private var scope: CoroutineScope? = null
    private val mainHandler = Handler(Looper.getMainLooper())
    private val iconSemaphore = Semaphore(4)
    private val iconCache = LruCache<String, ByteArray>(160)

    companion object {
        const val CHANNEL_NAME = "com.phantom.app/platform"
        const val SCAN_PROGRESS_CHANNEL_NAME = "com.phantom.app/per_app_scan_progress"
        const val REQUEST_IGNORE_BATTERY_OPTIMIZATIONS = 44
        const val REQUEST_GET_INSTALLED_APPS = 45
        const val GET_INSTALLED_APPS_PERMISSION = "com.android.permission.GET_INSTALLED_APPS"

        enum class Trigger(val method: String) {
            IsIgnoringBatteryOptimizations("is_ignoring_battery_optimizations"),
            RequestIgnoreBatteryOptimizations("request_ignore_battery_optimizations"),
            GetInstalledPackages("get_installed_packages"),
            GetPackagesIcon("get_package_icon"),
            GetPerAppProxyConfig("get_per_app_proxy_config"),
            SetPerAppProxyConfig("set_per_app_proxy_config"),
            ScanChinaApps("scan_china_apps"),
            ReloadVpn("reload_vpn"),
            RequestInstalledAppsPermission("request_installed_apps_permission"),
            OpenAppSettings("open_app_settings"),
        }
    }

    override fun onAttachedToEngine(flutterPluginBinding: FlutterPlugin.FlutterPluginBinding) {
        scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)
        val taskQueue = flutterPluginBinding.binaryMessenger.makeBackgroundTaskQueue()
        channel = MethodChannel(
            flutterPluginBinding.binaryMessenger,
            CHANNEL_NAME,
            StandardMethodCodec.INSTANCE,
            taskQueue
        ).apply { setMethodCallHandler(this@PlatformSettingsHandler) }

        scanProgressChannel = EventChannel(
            flutterPluginBinding.binaryMessenger,
            SCAN_PROGRESS_CHANNEL_NAME
        ).apply {
            setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    scanProgressSink = events
                }

                override fun onCancel(arguments: Any?) {
                    scanProgressSink = null
                }
            })
        }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        cancelPendingResults()
        scope?.cancel()
        scope = null
        iconCache.evictAll()
        scanProgressSink = null
        scanProgressChannel?.setStreamHandler(null)
        scanProgressChannel = null
        channel?.setMethodCallHandler(null)
        channel = null
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        attachActivity(binding)
    }

    override fun onDetachedFromActivityForConfigChanges() {
        detachActivity()
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) {
        attachActivity(binding)
    }

    override fun onDetachedFromActivity() {
        cancelPendingResults()
        detachActivity()
    }

    private fun cancelPendingResults() {
        mainHandler.post {
            ignoreRequestResult?.let { pending ->
                ignoreRequestResult = null
                pending.success(false)
            }
            installedAppsPermissionResult?.let { pending ->
                installedAppsPermissionResult = null
                pending.success(false)
            }
        }
    }

    private fun attachActivity(binding: ActivityPluginBinding) {
        detachActivity()
        activityBinding = binding
        activity = binding.activity
        binding.addActivityResultListener(this)
        binding.addRequestPermissionsResultListener(this)
    }

    private fun detachActivity() {
        activityBinding?.removeActivityResultListener(this)
        activityBinding?.removeRequestPermissionsResultListener(this)
        activityBinding = null
        activity = null
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode == REQUEST_IGNORE_BATTERY_OPTIMIZATIONS) {
            val pending = ignoreRequestResult
            ignoreRequestResult = null
            pending?.let { mainHandler.post { it.success(resultCode == Activity.RESULT_OK) } }
            return true
        }
        return false
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ): Boolean {
        if (requestCode == REQUEST_GET_INSTALLED_APPS) {
            val granted = grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
            val pending = installedAppsPermissionResult
            installedAppsPermissionResult = null
            pending?.let { mainHandler.post { it.success(granted) } }
            return true
        }
        return false
    }

    @SuppressLint("BatteryLife")
    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            Trigger.IsIgnoringBatteryOptimizations.method -> handleIsIgnoringBatteryOptimizations(result)
            Trigger.RequestIgnoreBatteryOptimizations.method -> handleRequestIgnoreBatteryOptimizations(result)
            Trigger.GetInstalledPackages.method -> handleGetInstalledPackages(result)
            Trigger.GetPackagesIcon.method -> handleGetPackagesIcon(call, result)
            Trigger.GetPerAppProxyConfig.method -> handleGetPerAppProxyConfig(result)
            Trigger.SetPerAppProxyConfig.method -> handleSetPerAppProxyConfig(call, result)
            Trigger.ScanChinaApps.method -> handleScanChinaApps(call, result)
            Trigger.ReloadVpn.method -> handleReloadVpn(result)
            Trigger.RequestInstalledAppsPermission.method -> handleRequestInstalledAppsPermission(result)
            Trigger.OpenAppSettings.method -> handleOpenAppSettings(result)
            else -> result.notImplemented()
        }
    }

    private fun handleIsIgnoringBatteryOptimizations(result: MethodChannel.Result) {
        val ignored = runCatching {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                Application.powerManager.isIgnoringBatteryOptimizations(Application.application.packageName)
            } else {
                true
            }
        }.getOrDefault(true)
        mainHandler.post { result.success(ignored) }
    }

    private fun handleRequestIgnoreBatteryOptimizations(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) {
            mainHandler.post { result.success(true) }
            return
        }
        mainHandler.post {
            val currentActivity = activity
            if (currentActivity == null) {
                result.success(false)
                return@post
            }
            ignoreRequestResult?.let { prev ->
                ignoreRequestResult = null
                prev.success(false)
            }
            val intent = Intent(
                android.provider.Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS,
                Uri.parse("package:${Application.application.packageName}")
            )
            ignoreRequestResult = result
            runCatching {
                currentActivity.startActivityForResult(intent, REQUEST_IGNORE_BATTERY_OPTIMIZATIONS)
            }.onFailure {
                ignoreRequestResult = null
                result.success(false)
            }
        }
    }

    private fun handleGetInstalledPackages(result: MethodChannel.Result) {
        val coroutineScope = scope ?: run {
            mainHandler.post { result.error("ENGINE_DETACHED", "PlatformSettingsHandler is detached", null) }
            return
        }
        coroutineScope.launch {
            runCatching {
                val selfPackage = Application.application.packageName
                val queryResult = InstalledPackageQuery.queryInstalledPackages(
                    packageManager = packageManager,
                    selfPackage = selfPackage,
                    includePermissions = true,
                )
                val candidates = queryResult.packages
                val hasInternetMetadata = queryResult.hasInternetMetadata
                val chunkSize = ((candidates.size + 7) / 8).coerceAtLeast(1)
                coroutineScope {
                    candidates.chunked(chunkSize).map { chunk ->
                        async {
                            chunk.map { (pkg, app) ->
                                createAppWireRow(pkg, app, hasInternetMetadata)
                            }
                        }
                    }.awaitAll().flatten()
                }
            }.onSuccess { rows ->
                mainHandler.post { result.success(rows) }
            }.onFailure { e ->
                mainHandler.post { result.error("GET_PACKAGES_ERROR", e.message, null) }
            }
        }
    }

    private fun handleRequestInstalledAppsPermission(result: MethodChannel.Result) {
        mainHandler.post {
            val currentActivity = activity
            if (currentActivity == null) {
                result.success(false)
                return@post
            }
            val permissionDefined = runCatching {
                packageManager.getPermissionInfo(GET_INSTALLED_APPS_PERMISSION, 0)
            }.isSuccess
            if (!permissionDefined) {
                result.success(false)
                return@post
            }
            // Return false when already granted (e.g. ROM Blank Pass) since no prompt was shown
            // and permission state did not change.
            if (ContextCompat.checkSelfPermission(currentActivity, GET_INSTALLED_APPS_PERMISSION) ==
                PackageManager.PERMISSION_GRANTED
            ) {
                result.success(false)
                return@post
            }
            installedAppsPermissionResult?.let { prev ->
                installedAppsPermissionResult = null
                prev.success(false)
            }
            installedAppsPermissionResult = result
            runCatching {
                ActivityCompat.requestPermissions(
                    currentActivity,
                    arrayOf(GET_INSTALLED_APPS_PERMISSION),
                    REQUEST_GET_INSTALLED_APPS,
                )
            }.onFailure {
                installedAppsPermissionResult = null
                result.success(false)
            }
        }
    }

    private fun handleOpenAppSettings(result: MethodChannel.Result) {
        mainHandler.post {
            val currentActivity = activity
            val context = currentActivity ?: Application.application
            val intent = Intent(
                android.provider.Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                Uri.parse("package:${Application.application.packageName}"),
            ).apply {
                if (currentActivity == null) {
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                }
            }
            val opened = runCatching {
                context.startActivity(intent)
                true
            }.getOrDefault(false)
            result.success(opened)
        }
    }

    private fun createAppWireRow(
        packageInfo: PackageInfo,
        appInfo: ApplicationInfo,
        hasInternetMetadata: Boolean,
    ): List<Any> {
        val isSystem = (appInfo.flags and ApplicationInfo.FLAG_SYSTEM) != 0
        val hasInternet = if (hasInternetMetadata) {
            packageInfo.requestedPermissions?.contains(Manifest.permission.INTERNET) == true
        } else {
            true
        }
        val isDisabled = !appInfo.enabled
        val label = runCatching { appInfo.loadLabel(packageManager).toString() }
            .getOrElse { packageInfo.packageName }
        return listOf(
            packageInfo.packageName,
            label,
            appInfo.uid,
            isSystem,
            !hasInternet,
            isDisabled,
            packageInfo.firstInstallTime,
            packageInfo.lastUpdateTime,
        )
    }

    private fun handleGetPackagesIcon(call: MethodCall, result: MethodChannel.Result) {
        val args = call.arguments as? Map<*, *>
        val packageName = args?.get("packageName") as? String
        if (packageName.isNullOrEmpty()) {
            mainHandler.post { result.success(null) }
            return
        }
        val targetSize = ((args["size"] as? Number)?.toInt() ?: 72).coerceIn(32, 192)
        val cacheKey = "$packageName@$targetSize"
        iconCache.get(cacheKey)?.let { cached ->
            mainHandler.post { result.success(cached) }
            return
        }
        val coroutineScope = scope ?: run {
            mainHandler.post { result.success(null) }
            return
        }
        coroutineScope.launch {
            val bytes = iconSemaphore.withPermit {
                iconCache.get(cacheKey)?.let { return@withPermit it }
                runCatching {
                    val drawable = packageManager.getApplicationIcon(packageName)

                    var shouldRecycle = false
                    val bitmap = if (drawable is BitmapDrawable && drawable.bitmap != null) {
                        val src = drawable.bitmap
                        if (src.width == targetSize && src.height == targetSize) {
                            src
                        } else {
                            val scaled = Bitmap.createScaledBitmap(src, targetSize, targetSize, true)
                            shouldRecycle = scaled !== src
                            scaled
                        }
                    } else {
                        shouldRecycle = true
                        val out = Bitmap.createBitmap(targetSize, targetSize, Bitmap.Config.ARGB_8888)
                        val canvas = Canvas(out)
                        drawable.setBounds(0, 0, targetSize, targetSize)
                        drawable.draw(canvas)
                        out
                    }
                    try {
                        val stream = ByteArrayOutputStream(2048)
                        val format = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                            Bitmap.CompressFormat.WEBP_LOSSY
                        } else {
                            @Suppress("DEPRECATION")
                            Bitmap.CompressFormat.WEBP
                        }
                        bitmap.compress(format, 85, stream)
                        stream.toByteArray().also { encoded ->
                            if (encoded.isNotEmpty()) {
                                iconCache.put(cacheKey, encoded)
                            }
                        }
                    } finally {
                        if (shouldRecycle && !bitmap.isRecycled) {
                            bitmap.recycle()
                        }
                    }
                }.getOrNull()
            }
            mainHandler.post { result.success(bytes) }
        }
    }

    private fun handleGetPerAppProxyConfig(result: MethodChannel.Result) {
        val config = mapOf(
            "enabled" to Settings.perAppProxyEnabled,
            "mode" to Settings.perAppProxyMode,
            "list" to Settings.perAppProxyList.toList(),
            "managedMode" to Settings.perAppProxyManagedMode,
            "managedList" to Settings.perAppProxyManagedList.toList(),
            "managedOverrides" to Settings.perAppProxyManagedOverrides.toList(),
        )
        mainHandler.post { result.success(config) }
    }

    private fun handleSetPerAppProxyConfig(call: MethodCall, result: MethodChannel.Result) {
        val coroutineScope = scope ?: run {
            mainHandler.post { result.error("ENGINE_DETACHED", "PlatformSettingsHandler is detached", null) }
            return
        }
        coroutineScope.launch {
            runCatching {
                val args = call.arguments as? Map<*, *> ?: emptyMap<String, Any>()
                Settings.savePerAppProxyConfig(
                    enabled = args["enabled"] as? Boolean,
                    mode = args["mode"] as? String,
                    list = (args["list"] as? List<*>)?.mapNotNull { it as? String }?.toSet(),
                    managedMode = args["managedMode"] as? Boolean,
                    managedList = (args["managedList"] as? List<*>)?.mapNotNull { it as? String }?.toSet(),
                    managedOverrides = (args["managedOverrides"] as? List<*>)?.mapNotNull { it as? String }?.toSet(),
                )
                true
            }.onSuccess { ok ->
                mainHandler.post { result.success(ok) }
            }.onFailure { e ->
                mainHandler.post { result.error("SET_PER_APP_CONFIG_ERROR", e.message, null) }
            }
        }
    }

    private fun handleScanChinaApps(call: MethodCall, result: MethodChannel.Result) {
        val coroutineScope = scope ?: run {
            mainHandler.post { result.error("ENGINE_DETACHED", "PlatformSettingsHandler is detached", null) }
            return
        }
        coroutineScope.launch {
            runCatching {
                val args = call.arguments as? Map<*, *> ?: emptyMap<String, Any>()
                val targetPackages = (args["packages"] as? List<*>)
                    ?.mapNotNull { it as? String }
                    ?.toSet()
                val saveToManaged = args["saveToManaged"] as? Boolean ?: false

                val matched = PerAppProxyScanner.scanChinaApps(targetPackages) { current, total ->
                    val payload = mapOf("current" to current, "total" to total)
                    mainHandler.post { scanProgressSink?.success(payload) }
                }

                if (saveToManaged) {
                    Settings.perAppProxyManagedList = matched
                }
                matched.sorted()
            }.onSuccess { list ->
                mainHandler.post { result.success(list) }
            }.onFailure { e ->
                mainHandler.post { result.error("SCAN_CHINA_APPS_ERROR", e.message, null) }
            }
        }
    }

    private fun handleReloadVpn(result: MethodChannel.Result) {
        mainHandler.post {
            val reloaded = runCatching {
                if (MainActivity.isInstanceReady() &&
                    MainActivity.instance.serviceStatus.value == Status.Started
                ) {
                    BoxService.reload()
                    true
                } else {
                    false
                }
            }.getOrDefault(false)
            result.success(reloaded)
        }
    }
}
