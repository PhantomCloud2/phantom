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
import kotlinx.coroutines.DelicateCoroutinesApi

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

    @OptIn(DelicateCoroutinesApi::class)
    fun broadcast(work: (IServiceCallback) -> Unit) {
        coroutineScope.launch(Dispatchers.Main) {
            executeBroadcast(work)
        }
    }

    private suspend fun executeBroadcast(work: (IServiceCallback) -> Unit) {
        broadcastLock.withLock {
            val count = callbacks.beginBroadcast()
            try {
                repeat(count) {
                    try {
                        work(callbacks.getBroadcastItem(it))
                    } catch (_: Exception) {
                    }
                }
            } finally {
                callbacks.finishBroadcast()
            }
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
