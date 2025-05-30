package com.phantom.bg

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch
import com.phantom.Settings
import com.phantom.constant.Action

class BootReceiver : BroadcastReceiver() {

    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Default)

    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            Intent.ACTION_BOOT_COMPLETED, Intent.ACTION_MY_PACKAGE_REPLACED -> {
                handleBootOrUpdate(context)
            }
        }
    }

    private fun handleBootOrUpdate(context: Context) {
        scope.launch {
            if (Settings.startedByUser) {
                context.sendBroadcast(Intent(Action.SERVICE))
            }
        }
    }
}