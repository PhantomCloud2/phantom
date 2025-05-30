package com.phantom.bg

import android.os.RemoteCallbackList
import androidx.lifecycle.MutableLiveData
import com.phantom.IService
import com.phantom.IServiceCallback
import com.phantom.constant.Status
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.MainScope
import kotlinx.coroutines.launch
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock

class ServiceBinder(private val status: MutableLiveData<Status>) : IService.Stub() {
    private val callbacks = RemoteCallbackList<IServiceCallback>()
    private val broadcastLock = Mutex()
    private val coroutineScope = MainScope()

    init {
        observeStatusChanges()
    }

    private fun observeStatusChanges() {
        status.observeForever { newStatus ->
            broadcastStatusChange(newStatus)
        }
    }

    private fun broadcastStatusChange(newStatus: Status) {
        broadcast { callback ->
            callback.onServiceStatusChanged(newStatus.ordinal)
        }
    }

    fun broadcast(work: (IServiceCallback) -> Unit) {
        coroutineScope.launch(Dispatchers.Main) {
            executeBroadcast(work)
        }
    }

    private suspend fun executeBroadcast(work: (IServiceCallback) -> Unit) {
        broadcastLock.withLock {
            val count = callbacks.beginBroadcast()
            try {
                for (i in 0 until count) {
                    executeSingleCallback(i, work)
                }
            } finally {
                callbacks.finishBroadcast()
            }
        }
    }

    private fun executeSingleCallback(index: Int, work: (IServiceCallback) -> Unit) {
        try {
            work(callbacks.getBroadcastItem(index))
        } catch (_: Exception) {
        }
    }

    override fun getStatus(): Int = (status.value ?: Status.Stopped).ordinal

    override fun registerCallback(callback: IServiceCallback) {
        callbacks.register(callback)
    }

    override fun unregisterCallback(callback: IServiceCallback?) {
        callbacks.unregister(callback)
    }

    fun close() {
        callbacks.kill()
    }
}
