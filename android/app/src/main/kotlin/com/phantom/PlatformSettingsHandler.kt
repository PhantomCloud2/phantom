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
import android.net.Uri
import android.os.Build
import android.util.Base64
import com.google.gson.Gson
import com.google.gson.annotations.SerializedName
import com.phantom.Application.Companion.packageManager
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.PluginRegistry
import io.flutter.plugin.common.StandardMethodCodec
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.GlobalScope
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.io.ByteArrayOutputStream

class PlatformSettingsHandler : FlutterPlugin, MethodChannel.MethodCallHandler, ActivityAware,
    PluginRegistry.ActivityResultListener {
    private var channel: MethodChannel? = null
    private var activity: Activity? = null
    private lateinit var ignoreRequestResult: MethodChannel.Result

    companion object {
        const val CHANNEL_NAME = "com.phantom.app/platform"
        const val REQUEST_IGNORE_BATTERY_OPTIMIZATIONS = 44
        val gson = Gson()

        enum class Trigger(val method: String) {
            IsIgnoringBatteryOptimizations("is_ignoring_battery_optimizations"),
            RequestIgnoreBatteryOptimizations("request_ignore_battery_optimizations"),
            GetInstalledPackages("get_installed_packages"),
            GetPackagesIcon("get_package_icon"),
        }
    }

    override fun onAttachedToEngine(flutterPluginBinding: FlutterPlugin.FlutterPluginBinding) {
        val taskQueue = flutterPluginBinding.binaryMessenger.makeBackgroundTaskQueue()
        channel = MethodChannel(
            flutterPluginBinding.binaryMessenger,
            CHANNEL_NAME,
            StandardMethodCodec.INSTANCE,
            taskQueue
        ).apply { setMethodCallHandler(this@PlatformSettingsHandler) }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel?.setMethodCallHandler(null)
        channel = null
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        activity = binding.activity
        binding.addActivityResultListener(this)
    }

    override fun onDetachedFromActivityForConfigChanges() {
        activity = null
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) {
        activity = binding.activity
        binding.addActivityResultListener(this)
    }

    override fun onDetachedFromActivity() {
        activity = null
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode == REQUEST_IGNORE_BATTERY_OPTIMIZATIONS) {
            ignoreRequestResult.success(resultCode == Activity.RESULT_OK)
            return true
        }
        return false
    }

    data class AppItem(
        @SerializedName("package-name") val packageName: String,
        @SerializedName("name") val name: String,
        @SerializedName("is-system-app") val isSystemApp: Boolean
    )

    @SuppressLint("BatteryLife")
    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            Trigger.IsIgnoringBatteryOptimizations.method -> handleIsIgnoringBatteryOptimizations(result)
            Trigger.RequestIgnoreBatteryOptimizations.method -> handleRequestIgnoreBatteryOptimizations(result)
            Trigger.GetInstalledPackages.method -> handleGetInstalledPackages(result)
            Trigger.GetPackagesIcon.method -> handleGetPackagesIcon(call, result)
            else -> result.notImplemented()
        }
    }

    private fun handleIsIgnoringBatteryOptimizations(result: MethodChannel.Result) {
        result.runCatching {
            success(
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    Application.powerManager.isIgnoringBatteryOptimizations(Application.application.packageName)
                } else {
                    true
                }
            )
        }
    }

    private fun handleRequestIgnoreBatteryOptimizations(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) {
            return result.success(true)
        }
        val intent = Intent(
            android.provider.Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS,
            Uri.parse("package:${Application.application.packageName}")
        )
        ignoreRequestResult = result
        activity?.startActivityForResult(intent, REQUEST_IGNORE_BATTERY_OPTIMIZATIONS)
    }

    private fun handleGetInstalledPackages(result: MethodChannel.Result) {
        GlobalScope.launch {
            result.runCatching {
                val installedPackages = getInstalledPackages()
                val list = mutableListOf<AppItem>()
                installedPackages.forEach { packageInfo ->
                    if (shouldIncludePackage(packageInfo)) {
                        list.add(createAppItem(packageInfo))
                    }
                }
                list.sortBy { it.name }
                success(gson.toJson(list))
            }
        }
    }

    private suspend fun getInstalledPackages() = withContext(Dispatchers.IO) {
        val flag = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            PackageManager.GET_PERMISSIONS or PackageManager.MATCH_UNINSTALLED_PACKAGES
        } else {
            @Suppress("DEPRECATION")
            PackageManager.GET_PERMISSIONS or PackageManager.GET_UNINSTALLED_PACKAGES
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            packageManager.getInstalledPackages(PackageManager.PackageInfoFlags.of(flag.toLong()))
        } else {
            @Suppress("DEPRECATION")
            packageManager.getInstalledPackages(flag)
        }
    }

    private fun shouldIncludePackage(packageInfo: PackageInfo): Boolean {
        return packageInfo.packageName != Application.application.packageName &&
                (packageInfo.requestedPermissions?.contains(Manifest.permission.INTERNET) == true
                        || packageInfo.packageName == "android")
    }

    private fun createAppItem(packageInfo: PackageInfo): AppItem {
        return AppItem(
            packageInfo.packageName,
            packageInfo.applicationInfo?.loadLabel(packageManager)?.toString() ?: packageInfo.packageName,
            packageInfo.applicationInfo?.flags?.and(ApplicationInfo.FLAG_SYSTEM) == 1
        )
    }

    private fun handleGetPackagesIcon(call: MethodCall, result: MethodChannel.Result) {
        result.runCatching {
            val args = call.arguments as Map<*, *>
            val packageName = args["packageName"] as String
            val drawable = packageManager.getApplicationIcon(packageName)
            val bitmap = Bitmap.createBitmap(
                drawable.intrinsicWidth,
                drawable.intrinsicHeight,
                Bitmap.Config.ARGB_8888
            )
            val canvas = Canvas(bitmap)
            drawable.setBounds(0, 0, canvas.width, canvas.height)
            drawable.draw(canvas)
            val byteArrayOutputStream = ByteArrayOutputStream()
            bitmap.compress(Bitmap.CompressFormat.PNG, 100, byteArrayOutputStream)
            val base64 = Base64.encodeToString(byteArrayOutputStream.toByteArray(), Base64.NO_WRAP)
            success(base64)
        }
    }
}