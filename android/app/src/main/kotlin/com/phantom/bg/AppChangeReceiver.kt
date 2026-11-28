package com.phantom.bg

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.util.Log
import com.phantom.Settings
import com.phantom.utils.PerAppProxyScanner
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch

class AppChangeReceiver : BroadcastReceiver() {
    companion object {
        private const val TAG = "AppChangeReceiver"
    }

    override fun onReceive(context: Context, intent: Intent) {
        if (!Settings.perAppProxyEnabled || !Settings.perAppProxyManagedMode) {
            return
        }
        val packageName = intent.data?.schemeSpecificPart ?: return
        val action = intent.action ?: return
        val isReplacing = intent.getBooleanExtra(Intent.EXTRA_REPLACING, false)

        val pendingResult = goAsync()
        CoroutineScope(Dispatchers.IO).launch {
            try {
                if (!Settings.perAppProxyEnabled || !Settings.perAppProxyManagedMode) {
                    return@launch
                }
                when (action) {
                    Intent.ACTION_PACKAGE_REMOVED -> {
                        if (!isReplacing) {
                            Settings.updatePerAppProxyManagedList { it.remove(packageName) }
                            Settings.updatePerAppProxyManagedOverrides { it.remove(packageName) }
                        }
                    }
                    Intent.ACTION_PACKAGE_ADDED, Intent.ACTION_PACKAGE_REPLACED -> {
                        val isChina = PerAppProxyScanner.scanSinglePackage(packageName) ?: return@launch
                        Settings.updatePerAppProxyManagedList { list ->
                            if (isChina) {
                                list.add(packageName)
                            } else {
                                list.remove(packageName)
                            }
                        }
                        Log.d(TAG, "Incremental scan for $packageName: isChina=$isChina")
                    }
                }
            } catch (e: Exception) {
                Log.e(TAG, "Failed incremental scan for $packageName", e)
            } finally {
                pendingResult.finish()
            }
        }
    }
}
