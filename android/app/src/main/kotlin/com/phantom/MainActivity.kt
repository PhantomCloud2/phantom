package com.phantom

import android.Manifest
import android.content.Intent
import android.net.VpnService
import android.os.Build
import androidx.activity.result.contract.ActivityResultContracts
import androidx.appcompat.app.AppCompatActivity
import androidx.core.content.ContextCompat
import androidx.lifecycle.MutableLiveData
import androidx.lifecycle.lifecycleScope
import com.phantom.bg.ServiceConnection
import com.phantom.bg.ServiceNotification
import com.phantom.bg.VPNService
import com.phantom.constant.Alert
import com.phantom.constant.Status
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import java.util.LinkedList
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

class MainActivity : FlutterFragmentActivity(), ServiceConnection.Callback {
    companion object {
        lateinit var instance: MainActivity
        private const val MAX_LOG_SIZE = 300

        fun isInstanceReady(): Boolean = ::instance.isInitialized
    }

    private val connection = ServiceConnection(this, this)
    val logList = LinkedList<String>()
    var logCallback: ((Boolean) -> Unit)? = null
    val serviceStatus = MutableLiveData(Status.Stopped)
    val serviceAlerts = MutableLiveData<ServiceEvent?>(null)
    private var isRequestingNotificationPermission = false

    private val vpnActivityResultLauncher =
            registerForActivityResult(ActivityResultContracts.StartActivityForResult()) { result ->
                if (result.resultCode == AppCompatActivity.RESULT_OK) {
                    startVPN()
                } else {
                    onServiceAlert(Alert.RequestVPNPermission, null)
                }
            }

    private val notificationPermissionLauncher =
            registerForActivityResult(ActivityResultContracts.RequestPermission()) { _ ->
                isRequestingNotificationPermission = false
                // 无论允许还是拒绝通知权限，都不阻断连接
                startVPN()
            }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        instance = this
        reconnect()
        setupFlutterPlugins(flutterEngine)
    }

    private fun setupFlutterPlugins(flutterEngine: FlutterEngine) {
        with(flutterEngine.plugins) {
            add(MethodHandler(lifecycleScope))
            add(PlatformSettingsHandler())
            add(EventHandler())
            add(LogHandler())
            add(GroupsChannel(lifecycleScope))
            add(ActiveGroupsChannel(lifecycleScope))
            add(StatsChannel(lifecycleScope))
        }
    }

    fun reconnect() = connection.reconnect()

    fun startService() {
        if (isRequestingNotificationPermission) {
            return
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
                !ServiceNotification.checkPermission() &&
                !Settings.notificationPermissionRequested) {
            isRequestingNotificationPermission = true
            Settings.notificationPermissionRequested = true
            notificationPermissionLauncher.launch(Manifest.permission.POST_NOTIFICATIONS)
            return
        }
        startVPN()
    }

    private fun startVPN() {
        lifecycleScope.launch(Dispatchers.IO) {
            if (!prepare()) {
                startVPNService()
            }
        }
    }

    private suspend fun prepare() =
            withContext(Dispatchers.Main) {
                try {
                    VpnService.prepare(this@MainActivity)?.let {
                        vpnActivityResultLauncher.launch(it)
                        true
                    }
                            ?: false
                } catch (e: Exception) {
                    onServiceAlert(Alert.RequestVPNPermission, e.message)
                    true
                }
            }

    private suspend fun startVPNService() {
        val intent = Intent(Application.application, VPNService::class.java)
        withContext(Dispatchers.Main) {
            ContextCompat.startForegroundService(Application.application, intent)
        }
    }

    override fun onServiceStatusChanged(status: Status) {
        serviceStatus.postValue(status)
    }

    override fun onServiceAlert(type: Alert, message: String?) {
        serviceAlerts.postValue(ServiceEvent(Status.Stopped, type, message))
    }

    override fun onServiceWriteLog(message: String?) {
        if (logList.size > MAX_LOG_SIZE) {
            logList.removeFirst()
        }
        logList.addLast(message ?: "")
        logCallback?.invoke(false)
    }

    override fun onServiceResetLogs(messages: MutableList<String>) {
        logList.apply {
            clear()
            addAll(messages)
        }
        logCallback?.invoke(true)
    }

    override fun onDestroy() {
        connection.disconnect()
        super.onDestroy()
    }
}
