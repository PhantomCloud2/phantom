package com.phantom

import android.Manifest
import android.annotation.SuppressLint
import android.content.Intent
import android.content.pm.PackageManager
import android.net.VpnService
import android.os.Build
import androidx.activity.result.contract.ActivityResultContracts
import androidx.appcompat.app.AppCompatActivity
import androidx.core.app.ActivityCompat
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
        private const val NOTIFICATION_PERMISSION_REQUEST_CODE = 1010
        private const val MAX_LOG_SIZE = 300
    }

    private val connection = ServiceConnection(this, this)
    val logList = LinkedList<String>()
    var logCallback: ((Boolean) -> Unit)? = null
    val serviceStatus = MutableLiveData(Status.Stopped)
    val serviceAlerts = MutableLiveData<ServiceEvent?>(null)

    private val vpnActivityResultLauncher =
            registerForActivityResult(ActivityResultContracts.StartActivityForResult()) { result ->
                if (result.resultCode == AppCompatActivity.RESULT_OK) {
                    startService()
                } else {
                    onServiceAlert(Alert.RequestVPNPermission, null)
                }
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
        if (!ServiceNotification.checkPermission()) {
            grantNotificationPermission()
            return
        }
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

    @SuppressLint("NewApi")
    private fun grantNotificationPermission() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            ActivityCompat.requestPermissions(
                    this,
                    arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                    NOTIFICATION_PERMISSION_REQUEST_CODE
            )
        }
    }

    override fun onRequestPermissionsResult(
            requestCode: Int,
            permissions: Array<out String>,
            grantResults: IntArray
    ) {
        if (requestCode == NOTIFICATION_PERMISSION_REQUEST_CODE) {
            if (grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED) {
                startService()
            } else {
                onServiceAlert(Alert.RequestNotificationPermission, null)
            }
        }
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }
}
