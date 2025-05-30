package com.phantom.bg

import android.app.Service
import android.content.Intent
import android.os.IBinder

class ProxyService : Service(), PlatformInterfaceWrapper {

    private val service = BoxService(this, this)

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        return service.onStartCommand(intent, flags, startId)
    }

    override fun onBind(intent: Intent): IBinder {
        return service.onBind(intent)
    }

    override fun onDestroy() {
        service.onDestroy()
        super.onDestroy()
    }

    override fun writeLog(message: String) {
        service.writeLog(message)
    }
}