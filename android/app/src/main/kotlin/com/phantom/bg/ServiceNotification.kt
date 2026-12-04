package com.phantom.bg

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.ServiceInfo
import android.os.Build
import androidx.annotation.StringRes
import androidx.core.app.NotificationCompat
import androidx.core.app.ServiceCompat
import androidx.lifecycle.MutableLiveData
import com.phantom.Application
import com.phantom.MainActivity
import com.phantom.R
import com.phantom.Settings
import com.phantom.constant.Action
import com.phantom.constant.Status
import com.phantom.utils.CommandClient
import io.nekohasekai.libbox.Libbox
import io.nekohasekai.libbox.StatusMessage
import kotlinx.coroutines.DelicateCoroutinesApi
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.GlobalScope
import kotlinx.coroutines.withContext

class ServiceNotification(
    private val status: MutableLiveData<Status>,
    private val service: Service
) : BroadcastReceiver(), CommandClient.Handler {

    companion object {
        private const val NOTIFICATION_ID = 1
        private const val NOTIFICATION_CHANNEL = "service"
        private val PENDING_INTENT_FLAGS = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0

        fun checkPermission(): Boolean = 
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) true
            else Application.notification.areNotificationsEnabled()
    }

    private val commandClient = CommandClient(GlobalScope, CommandClient.ConnectionType.Status, this)
    private var receiverRegistered = false

    private val notificationBuilder by lazy {
        createNotificationBuilder()
    }

    private fun createNotificationBuilder(): NotificationCompat.Builder {
        return NotificationCompat.Builder(service, NOTIFICATION_CHANNEL)
            .setShowWhen(false)
            .setOngoing(true)
            .setContentTitle(service.getString(R.string.app_name))
            .setOnlyAlertOnce(true)
            .setSmallIcon(R.drawable.ic_notification)
            .setCategory(NotificationCompat.CATEGORY_SERVICE)
            .setBadgeIconType(NotificationCompat.BADGE_ICON_NONE)
            .setContentIntent(createContentIntent())
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .addAction(createStopAction())
    }

    private fun createContentIntent(): PendingIntent {
        val intent = Intent(service, MainActivity::class.java)
            .setFlags(Intent.FLAG_ACTIVITY_REORDER_TO_FRONT)
        return PendingIntent.getActivity(service, 0, intent, PENDING_INTENT_FLAGS)
    }

    private fun createStopAction(): NotificationCompat.Action {
        val stopIntent = Intent(Action.SERVICE_CLOSE).setPackage(service.packageName)
        val stopPendingIntent = PendingIntent.getBroadcast(service, 0, stopIntent, PENDING_INTENT_FLAGS)
        return NotificationCompat.Action.Builder(0, service.getText(R.string.stop), stopPendingIntent).build()
    }

    fun show(profileName: String, @StringRes contentTextId: Int) {
        createNotificationChannelIfNeeded()
        val notification = notificationBuilder
            .setContentTitle(profileName.takeIf { it.isNotBlank() } ?: service.getString(R.string.app_name))
            .setContentText(service.getString(contentTextId))
            .build()
        val foregroundServiceType = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE
        } else {
            0
        }
        ServiceCompat.startForeground(service, NOTIFICATION_ID, notification, foregroundServiceType)
    }

    private fun createNotificationChannelIfNeeded() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channelName = "${service.getString(R.string.app_name)} Service"
            val channel = NotificationChannel(NOTIFICATION_CHANNEL, channelName, NotificationManager.IMPORTANCE_LOW).apply {
                setShowBadge(false)
            }
            Application.notification.createNotificationChannel(channel)
        }
    }

    suspend fun start() {
        if (Settings.dynamicNotification) {
            commandClient.connect()
            withContext(Dispatchers.Main) {
                registerReceiver()
            }
        }
    }

    private fun registerReceiver() {
        if (receiverRegistered) return
        val filter = IntentFilter().apply {
            addAction(Intent.ACTION_SCREEN_ON)
            addAction(Intent.ACTION_SCREEN_OFF)
        }
        service.registerReceiver(this, filter)
        receiverRegistered = true
    }

    override fun updateStatus(status: StatusMessage) {
        val content = "${Libbox.formatBytes(status.uplink)}/s ↑\t${Libbox.formatBytes(status.downlink)}/s ↓"
        val updatedNotification = notificationBuilder.setContentText(content).build()
        Application.notificationManager.notify(NOTIFICATION_ID, updatedNotification)
    }

    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            Intent.ACTION_SCREEN_ON -> commandClient.connect()
            Intent.ACTION_SCREEN_OFF -> commandClient.disconnect()
        }
    }

    fun close() {
        commandClient.disconnect()
        ServiceCompat.stopForeground(service, ServiceCompat.STOP_FOREGROUND_REMOVE)
        if (receiverRegistered) {
            service.unregisterReceiver(this)
            receiverRegistered = false
        }
    }
}