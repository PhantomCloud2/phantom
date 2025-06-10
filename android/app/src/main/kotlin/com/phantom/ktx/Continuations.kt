package com.phantom.ktx

import kotlin.coroutines.Continuation
import kotlin.coroutines.resumeWithException

fun <T> Continuation<T>.tryResumeWithException(exception: Throwable) {
    try {
        resumeWith(Result.failure(exception))
    } catch (ignored: IllegalStateException) {
    }
}