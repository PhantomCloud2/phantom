package com.phantom.bg

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

class AppChangeReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        checkUpdate(context, intent)
    }

    private fun checkUpdate(context: Context, intent: Intent) {
    }
}