package com.phantom.bg

import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.Build
import android.os.IBinder
import android.os.ParcelFileDescriptor
import android.os.PowerManager
import android.util.Log
import androidx.annotation.RequiresApi
import androidx.core.content.ContextCompat
import androidx.lifecycle.MutableLiveData
import com.phantom.Application
import com.phantom.R
import com.phantom.Settings
import com.phantom.constant.Action
import com.phantom.constant.Alert
import com.phantom.constant.Status
import com.phantom.ktx.toStringIterator
import go.Seq
import io.nekohasekai.libbox.CommandServer
import io.nekohasekai.libbox.CommandServerHandler
import io.nekohasekai.libbox.Libbox
import io.nekohasekai.libbox.PlatformInterface
import io.nekohasekai.libbox.SystemProxyStatus
import kotlinx.coroutines.DelicateCoroutinesApi
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.GlobalScope
import kotlinx.coroutines.launch
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext
import java.io.File
import java.util.Locale

class BoxService(
    private val service: Service,
    private val platformInterface: PlatformInterface
) : CommandServerHandler {

    companion object {
        private var initializeOnce = false
        // Process-wide lifecycle serialization across VPNService recreations in the same process.
        private val serviceMutex = Mutex()
        // Single active owner; accessed exclusively under serviceMutex.
        private var activeCommandServer: CommandServer? = null

        private fun destroyCommandServer(server: CommandServer) {
            runCatching { server.closeService() }
            runCatching { server.close() }
            runCatching { Seq.destroyRef(server.refnum) }
        }

        private fun ensureDirectories(): Triple<File, File, File> {
            val baseDir = Application.application.filesDir
            val workingDir = File(baseDir, "working")
            val tempDir = Application.application.cacheDir
            for (dir in arrayOf(baseDir, workingDir, tempDir)) {
                if (!dir.isDirectory && !dir.mkdirs() && !dir.isDirectory) {
                    error("failed to create directory: ${dir.path}")
                }
            }
            return Triple(baseDir, workingDir, tempDir)
        }

        private fun initialize() {
            val (baseDir, workingDir, tempDir) = ensureDirectories()
            if (initializeOnce) return
            val setupOptions = io.nekohasekai.libbox.SetupOptions().apply {
                basePath = baseDir.path
                workingPath = workingDir.path
                tempPath = tempDir.path
                fixAndroidStack = Build.VERSION.SDK_INT >= Build.VERSION_CODES.N && Build.VERSION.SDK_INT <= Build.VERSION_CODES.N_MR1 ||
                        Build.VERSION.SDK_INT >= Build.VERSION_CODES.P
                crashReportSource = "Service"
            }
            Libbox.setup(setupOptions)
            initializeOnce = true
        }

        fun start() {
            val intent = runBlocking {
                withContext(Dispatchers.IO) {
                    Intent(Application.application, VPNService::class.java)
                }
            }
            ContextCompat.startForegroundService(Application.application, intent)
        }

        fun stop() {
            Application.application.sendBroadcast(
                Intent(Action.SERVICE_CLOSE).setPackage(
                    Application.application.packageName
                )
            )
        }

        fun reload() {
            Application.application.sendBroadcast(
                Intent(Action.SERVICE_RELOAD).setPackage(
                    Application.application.packageName
                )
            )
        }
    }

    @Volatile
    var fileDescriptor: ParcelFileDescriptor? = null
    private val status = MutableLiveData(Status.Stopped)
    private val binder = ServiceBinder(status)
    private val notification = ServiceNotification(status, service)
    @Volatile
    private var commandServer: CommandServer? = null
    private var receiverRegistered = false
    private var activeProfileName = ""

    private fun closeAndClearCommandServer() {
        val cs = commandServer ?: return
        commandServer = null
        if (activeCommandServer === cs) {
            activeCommandServer = null
            destroyCommandServer(cs)
        }
    }

    private suspend fun cleanupResourcesLocked(requireOwnedResources: Boolean = false) {
        val hadResources = commandServer != null || fileDescriptor != null
        runCatching { fileDescriptor?.close() }
        fileDescriptor = null
        closeAndClearCommandServer()
        if (activeCommandServer == null && (!requireOwnedResources || hadResources)) {
            DefaultNetworkMonitor.stop()
            Settings.startedByUser = false
        }
    }

    private val receiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            when (intent.action) {
                Action.SERVICE_CLOSE -> {
                    stopService()
                }
                Action.SERVICE_RELOAD -> {
                    serviceReload()
                }
                PowerManager.ACTION_DEVICE_IDLE_MODE_CHANGED -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                        serviceUpdateIdleMode()
                    }
                }
            }
        }
    }

    private fun startCommandServer() {
        activeCommandServer?.let { stale ->
            activeCommandServer = null
            destroyCommandServer(stale)
        }
        commandServer = null
        val server = CommandServer(this, platformInterface)
        try {
            server.start()
        } catch (e: Exception) {
            destroyCommandServer(server)
            throw e
        }
        this.commandServer = server
        activeCommandServer = server
    }

    private suspend fun startService(isReload: Boolean = false) {
        try {
            activeProfileName = Settings.activeProfileName
            if (!isReload) {
                val abortedBeforeStart = withContext(Dispatchers.Main) {
                    if (status.value == Status.Stopping || status.value == Status.Stopped) {
                        true
                    } else {
                        notification.show(activeProfileName, R.string.status_starting)
                        false
                    }
                }
                if (abortedBeforeStart) return
            }

            val selectedConfig = Settings.activeConfig
            if (selectedConfig.isBlank()) {
                stopAndAlert(Alert.EmptyConfiguration)
                return
            }

            DefaultNetworkMonitor.start()

            // Capture commandServer once; it could be nulled by a concurrent stopService()
            // (e.g. user taps stop while a reload is in progress). If null, stopService() is
            // already running the cleanup path - just return and let it finish.
            val cs = commandServer ?: return
            try {
                if (isReload) ensureDirectories()
                cs.startOrReloadService(selectedConfig, buildOverrideOptions())
            } catch (e: Exception) {
                stopAndAlert(Alert.CreateService, e.message)
                return
            }

            if (!isReload) {
                val abortedBeforeNotify = withContext(Dispatchers.Main) {
                    if (status.value == Status.Stopping || status.value == Status.Stopped) {
                        true
                    } else {
                        notification.show(activeProfileName, R.string.status_started)
                        false
                    }
                }
                if (abortedBeforeNotify) return
                notification.start()
            }

            val aborted = withContext(Dispatchers.Main) {
                if (status.value == Status.Stopping || status.value == Status.Stopped) {
                    if (!isReload) {
                        notification.close()
                    }
                    true
                } else {
                    if (service is VPNService) {
                        service.startHeartbeat()
                    }
                    binder.broadcast { it.onServiceResetLogs(mutableListOf()) }
                    status.value = Status.Started
                    false
                }
            }
            if (aborted) return
        } catch (e: Exception) {
            stopAndAlert(Alert.StartService, formatStartServiceError(e))
        }
    }

    private fun formatStartServiceError(e: Exception): String? {
        val raw = e.message
        val isFgsPermissionError = e is SecurityException && (
            raw?.contains("FOREGROUND_SERVICE", ignoreCase = true) == true ||
                raw?.contains("specialUse", ignoreCase = true) == true
            )
        if (isFgsPermissionError) {
            Log.e("BoxService", "Failed to start foreground service", e)
            return if (Locale.getDefault().language == "zh") {
                "系统前台服务权限异常（可能由覆盖安装、系统升级或系统权限限制引起），请彻底卸载当前应用后重新安装最新版本，或在系统设置中允许应用后台运行。"
            } else {
                "Foreground service permission denied by the system (often caused by an overwrite install, OS upgrade, or ROM restrictions). Please uninstall the app completely and reinstall the latest version, or allow background running in system settings."
            }
        }
        return raw
    }

    private fun buildOverrideOptions(): io.nekohasekai.libbox.OverrideOptions {
        val overrideOptions = io.nekohasekai.libbox.OverrideOptions()
        if (!Settings.perAppProxyEnabled) {
            return overrideOptions
        }
        val appList = Settings.getEffectivePerAppProxyList()
        val selfPackage = Application.application.packageName
        if (Settings.getEffectivePerAppProxyMode() == Settings.PER_APP_PROXY_MODE_INCLUDE) {
            overrideOptions.includePackage = (appList + selfPackage).toStringIterator()
        } else {
            val excluded = appList - selfPackage
            if (excluded.isNotEmpty()) {
                overrideOptions.excludePackage = excluded.toStringIterator()
            }
        }
        return overrideOptions
    }

    @OptIn(DelicateCoroutinesApi::class)
    override fun serviceReload() {
        // Return immediately from the Go JNI callback; actual work is asynchronous.
        // runBlocking here would deadlock Go's M:N scheduler, so we use a Mutex instead
        // to get the same serialization guarantee as hiddify.
        if (status.value == Status.Stopped || status.value == Status.Stopping) return
        GlobalScope.launch(Dispatchers.IO) {
            serviceMutex.withLock {
                // Double-check inside the lock: stopService() may have set Stopping
                // on the main thread after our pre-launch check above passed.
                if (status.value == Status.Stopped || status.value == Status.Stopping) return@withLock
                startService(isReload = true)
            }
        }
    }

    override fun getSystemProxyStatus(): SystemProxyStatus {
        val status = SystemProxyStatus()
        if (service is VPNService) {
            status.available = service.systemProxyAvailable
            status.enabled = service.systemProxyEnabled
        }
        return status
    }

    override fun setSystemProxyEnabled(isEnabled: Boolean) {
        serviceReload()
    }

    @OptIn(DelicateCoroutinesApi::class)
    @RequiresApi(Build.VERSION_CODES.M)
    private fun serviceUpdateIdleMode() {
        val idle = Application.powerManager.isDeviceIdleMode
        GlobalScope.launch(Dispatchers.IO) {
            serviceMutex.withLock {
                val cs = commandServer ?: return@withLock
                runCatching {
                    if (idle) {
                        cs.pause()
                    } else {
                        cs.wake()
                    }
                }
            }
        }
    }

    // Always called on main thread (receiver, serviceStop dispatch, onRevoke), so use status.value =
    // (synchronous) not postValue (async) - the synchronous write makes the Stopping state visible
    // to the double-check inside the serviceReload lock before that lock is acquired.
    @OptIn(DelicateCoroutinesApi::class)
    private fun stopService() {
        if (status.value == Status.Stopped) return
        status.value = Status.Stopping  // synchronous; visible to reload double-check before lock
        if (service is VPNService) {
            service.onTunnelStopping()
        }
        if (receiverRegistered) {
            runCatching { service.unregisterReceiver(receiver) }
            receiverRegistered = false
        }
        notification.close()
        GlobalScope.launch(Dispatchers.IO) {
            serviceMutex.withLock {
                // If a reload was holding the lock it has now finished; proceed with cleanup.
                // Also re-check Stopped: stopAndAlert() inside the lock may have already cleaned up.
                if (status.value == Status.Stopped) return@withLock
                cleanupResourcesLocked()
                withContext(Dispatchers.Main) {
                    status.value = Status.Stopped
                    service.stopSelf()
                }
            }
        }
    }

    @OptIn(DelicateCoroutinesApi::class)
    override fun serviceStop() {
        GlobalScope.launch(Dispatchers.Main) {
            stopService()
        }
    }

    override fun writeDebugMessage(message: String) {}

    override fun triggerNativeCrash() {}

    override fun connectSSHAgent(): Int = error("unsupported")

    private suspend fun stopAndAlert(type: Alert, message: String? = null) {
        if (service is VPNService) {
            service.stopHeartbeat()
        }
        cleanupResourcesLocked()
        withContext(Dispatchers.Main) {
            if (receiverRegistered) {
                runCatching { service.unregisterReceiver(receiver) }
                receiverRegistered = false
            }
            notification.close()
            binder.broadcast { callback ->
                callback.onServiceAlert(type.ordinal, message)
            }
            status.value = Status.Stopped
            service.stopSelf()
        }
    }

    @OptIn(DelicateCoroutinesApi::class)
    fun onStartCommand(): Int {
        if (status.value != Status.Stopped) return Service.START_NOT_STICKY
        status.value = Status.Starting

        if (!receiverRegistered) {
            ContextCompat.registerReceiver(service, receiver, IntentFilter().apply {
                addAction(Action.SERVICE_CLOSE)
                addAction(Action.SERVICE_RELOAD)
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    addAction(PowerManager.ACTION_DEVICE_IDLE_MODE_CHANGED)
                }
            }, ContextCompat.RECEIVER_NOT_EXPORTED)
            receiverRegistered = true
        }

        GlobalScope.launch(Dispatchers.IO) {
            serviceMutex.withLock {
                if (status.value == Status.Stopping || status.value == Status.Stopped) {
                    return@withLock
                }
                Settings.startedByUser = true
                try {
                    initialize()
                } catch (e: Exception) {
                    stopAndAlert(Alert.StartCommandServer, e.message)
                    return@withLock
                }
                try {
                    startCommandServer()
                } catch (e: Exception) {
                    stopAndAlert(Alert.StartCommandServer, e.message)
                    return@withLock
                }
                startService()
            }
        }
        return Service.START_NOT_STICKY
    }

    fun onBind(): IBinder {
        return binder
    }

    @OptIn(DelicateCoroutinesApi::class)
    fun onDestroy() {
        val needsCleanup = status.value != Status.Stopped || commandServer != null || fileDescriptor != null
        if (status.value != Status.Stopped) {
            status.value = Status.Stopping
        }
        if (receiverRegistered) {
            runCatching { service.unregisterReceiver(receiver) }
            receiverRegistered = false
        }
        notification.close()
        binder.close()
        if (!needsCleanup) return
        GlobalScope.launch(Dispatchers.IO) {
            serviceMutex.withLock {
                cleanupResourcesLocked(requireOwnedResources = true)
                withContext(Dispatchers.Main) {
                    status.value = Status.Stopped
                }
            }
        }
    }

    fun onRevoke() {
        stopService()
    }

    // --- CommandServerHandler: service lifecycle callbacks ---

}