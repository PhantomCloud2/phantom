package com.phantom.bg

import com.phantom.IService
import com.phantom.IServiceCallback
import com.phantom.constant.Action
import com.phantom.constant.Alert
import com.phantom.constant.Status
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.ServiceConnection
import android.os.IBinder
import android.os.RemoteException
import android.util.Log
import androidx.appcompat.app.AppCompatActivity
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.withContext

class ServiceConnection(
    private val context: Context,
    callback: Callback,
    private val register: Boolean = true,
) : ServiceConnection {

    companion object {
        private const val TAG = "ServiceConnection"
    }

    private val callback = ServiceCallback(callback)
    private var service: IService? = null

    val status: Status
        get() = service?.status?.let { Status.values()[it] } ?: Status.Stopped

    fun connect() {
        val intent = createServiceIntent()
        context.bindService(intent, this, AppCompatActivity.BIND_AUTO_CREATE)
    }

    fun disconnect() {
        try {
            context.unbindService(this)
        } catch (_: IllegalArgumentException) {
        }
    }

    fun reconnect() {
        disconnect()
        connect()
    }

    override fun onServiceConnected(name: ComponentName, binder: IBinder) {
        val service = IService.Stub.asInterface(binder)
        this.service = service
        try {
            if (register) service.registerCallback(callback)
            callback.onServiceStatusChanged(service.status)
        } catch (e: RemoteException) {
            Log.e(TAG, "Initialize service connection", e)
        }
    }

    override fun onServiceDisconnected(name: ComponentName?) {
        try {
            service?.unregisterCallback(callback)
        } catch (e: RemoteException) {
            Log.e(TAG, "Cleanup service connection", e)
        }
    }

    override fun onBindingDied(name: ComponentName?) {
        reconnect()
    }

    private fun createServiceIntent(): Intent = runBlocking {
        withContext(Dispatchers.IO) {
            Intent(context, VPNService::class.java).setAction(Action.SERVICE)
        }
    }

    interface Callback {
        fun onServiceStatusChanged(status: Status)
        fun onServiceAlert(type: Alert, message: String?) {}
        fun onServiceWriteLog(message: String?) {}
        fun onServiceResetLogs(messages: MutableList<String>) {}
    }

    private class ServiceCallback(private val callback: Callback) : IServiceCallback.Stub() {
        override fun onServiceStatusChanged(status: Int) {
            callback.onServiceStatusChanged(Status.values()[status])
        }

        override fun onServiceAlert(type: Int, message: String?) {
            callback.onServiceAlert(Alert.values()[type], message)
        }

        override fun onServiceWriteLog(message: String?) = callback.onServiceWriteLog(message)

        override fun onServiceResetLogs(messages: MutableList<String>) =
            callback.onServiceResetLogs(messages)
    }
}
