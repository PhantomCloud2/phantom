package com.phantom.ktx

import android.net.IpPrefix
import android.os.Build
import androidx.annotation.RequiresApi
import io.nekohasekai.libbox.RoutePrefix
import io.nekohasekai.libbox.StringIterator
import java.net.InetAddress

fun StringIterator.toList(): List<String> {
    return mutableListOf<String>().apply {
        while (hasNext()) {
            add(next())
        }
    }
}

fun Iterable<String>.toStringIterator(): StringIterator {
    val iter = iterator()
    return object : StringIterator {
        override fun hasNext() = iter.hasNext()
        override fun len() = 0 // not used by core
        override fun next() = iter.next()
    }
}

@RequiresApi(Build.VERSION_CODES.TIRAMISU)
fun RoutePrefix.toIpPrefix() = IpPrefix(InetAddress.getByName(address()), prefix())