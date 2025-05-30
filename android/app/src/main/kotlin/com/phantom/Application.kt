package com.phantom

import android.app.Application
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.net.ConnectivityManager
import android.os.PowerManager
import androidx.core.content.getSystemService
import com.phantom.bg.AppChangeReceiver
import go.Seq
import com.phantom.Application as BoxApplication

class Application : Application() {

    override fun attachBaseContext(base: Context?) {
        super.attachBaseContext(base)
        application = this
    }

    override fun onCreate() {
        super.onCreate()
        Seq.setContext(this)
        registerPackageChangeReceiver()
    }

    private fun registerPackageChangeReceiver() {
        registerReceiver(
            AppChangeReceiver(),
            IntentFilter(Intent.ACTION_PACKAGE_ADDED).apply {
                addDataScheme("package")
            }
        )
    }

    companion object {
        lateinit var application: BoxApplication
        val notification: NotificationManager by lazy { application.getSystemService<NotificationManager>()!! }
        val connectivity: ConnectivityManager by lazy { application.getSystemService<ConnectivityManager>()!! }
        val packageManager: android.content.pm.PackageManager by lazy { application.packageManager }
        val powerManager: PowerManager by lazy { application.getSystemService<PowerManager>()!! }
        val notificationManager: NotificationManager by lazy { application.getSystemService<NotificationManager>()!! }
    }
}