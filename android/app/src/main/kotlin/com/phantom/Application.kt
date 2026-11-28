package com.phantom

import android.app.Application
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.net.ConnectivityManager
import android.os.PowerManager
import androidx.core.content.ContextCompat
import androidx.core.content.getSystemService
import com.phantom.bg.AppChangeReceiver
import go.Seq
import io.nekohasekai.libbox.Libbox
import kotlinx.coroutines.GlobalScope
import java.util.Locale
import com.phantom.Application as BoxApplication
import kotlinx.coroutines.launch
import kotlinx.coroutines.Dispatchers
import android.net.wifi.WifiManager

class Application : Application() {

    override fun attachBaseContext(base: Context?) {
        super.attachBaseContext(base)
        application = this
    }

    override fun onCreate() {
        super.onCreate()
        Seq.setContext(this)
        runCatching {
            Libbox.setLocale(Locale.getDefault().toLanguageTag().replace("-", "_"))
        }

        ContextCompat.registerReceiver(
            this,
            AppChangeReceiver(),
            IntentFilter().apply {
                addAction(Intent.ACTION_PACKAGE_ADDED)
                addAction(Intent.ACTION_PACKAGE_REPLACED)
                addAction(Intent.ACTION_PACKAGE_REMOVED)
                addDataScheme("package")
            },
            ContextCompat.RECEIVER_EXPORTED
        )
    }

    companion object {
        lateinit var application: BoxApplication
        val notification: NotificationManager by lazy { application.getSystemService<NotificationManager>()!! }
        val connectivity: ConnectivityManager by lazy { application.getSystemService<ConnectivityManager>()!! }
        val packageManager: android.content.pm.PackageManager by lazy { application.packageManager }
        val powerManager: PowerManager by lazy { application.getSystemService<PowerManager>()!! }
        val notificationManager: NotificationManager by lazy { application.getSystemService<NotificationManager>()!! }
        val wifiManager by lazy { application.getSystemService<WifiManager>()!! }
    }
}