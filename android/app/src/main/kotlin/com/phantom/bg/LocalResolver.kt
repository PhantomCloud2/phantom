package com.phantom.bg

import android.net.DnsResolver
import android.os.Build
import android.os.CancellationSignal
import android.system.ErrnoException
import androidx.annotation.RequiresApi
import com.phantom.ktx.tryResumeWithException
import io.nekohasekai.libbox.ExchangeContext
import io.nekohasekai.libbox.LocalDNSTransport
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.asExecutor
import kotlinx.coroutines.runBlocking
import java.net.InetAddress
import java.net.UnknownHostException
import kotlin.coroutines.resume
import kotlin.coroutines.suspendCoroutine

object LocalResolver : LocalDNSTransport {

    private const val RCODE_NXDOMAIN = 3

    override fun raw() = Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q

    @RequiresApi(Build.VERSION_CODES.Q)
    override fun exchange(ctx: ExchangeContext, message: ByteArray) {
        runBlocking {
            val defaultNetwork = DefaultNetworkMonitor.require()
            suspendCoroutine<Unit> { continuation ->
                val signal = CancellationSignal()
                ctx.onCancel(signal::cancel)
                DnsResolver.getInstance().rawQuery(
                    defaultNetwork,
                    message,
                    DnsResolver.FLAG_NO_RETRY,
                    Dispatchers.IO.asExecutor(),
                    signal,
                    createExchangeCallback(ctx, continuation)
                )
            }
        }
    }

    override fun lookup(ctx: ExchangeContext, network: String, domain: String) {
        runBlocking {
            val defaultNetwork = DefaultNetworkMonitor.require()
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                performLookupForAndroidQ(ctx, defaultNetwork, network, domain)
            } else {
                performLookupForLowerVersions(ctx, defaultNetwork, domain)
            }
        }
    }

    @RequiresApi(Build.VERSION_CODES.Q)
    private suspend fun performLookupForAndroidQ(ctx: ExchangeContext, defaultNetwork: android.net.Network, network: String, domain: String) {
        suspendCoroutine<Unit> { continuation ->
            val signal = CancellationSignal()
            ctx.onCancel(signal::cancel)
            DnsResolver.getInstance().query(
                defaultNetwork,
                domain,
                getDnsResolverType(network),
                DnsResolver.FLAG_NO_RETRY,
                Dispatchers.IO.asExecutor(),
                signal,
                createLookupCallback(ctx, continuation)
            )
        }
    }

    private fun performLookupForLowerVersions(ctx: ExchangeContext, defaultNetwork: android.net.Network, domain: String) {
        val answer = try {
            defaultNetwork.getAllByName(domain)
        } catch (e: UnknownHostException) {
            ctx.errorCode(RCODE_NXDOMAIN)
            return
        }
        ctx.success(answer.mapNotNull { it.hostAddress }.joinToString("\n"))
    }

    @RequiresApi(Build.VERSION_CODES.Q)
    private fun createExchangeCallback(ctx: ExchangeContext, continuation: kotlin.coroutines.Continuation<Unit>): DnsResolver.Callback<ByteArray> {
        return object : DnsResolver.Callback<ByteArray> {
            override fun onAnswer(answer: ByteArray, rcode: Int) {
                if (rcode == 0) ctx.rawSuccess(answer) else ctx.errorCode(rcode)
                continuation.resume(Unit)
            }

            override fun onError(error: DnsResolver.DnsException) {
                handleDnsResolverError(error, ctx, continuation)
            }
        }
    }

    @RequiresApi(Build.VERSION_CODES.Q)
    private fun createLookupCallback(ctx: ExchangeContext, continuation: kotlin.coroutines.Continuation<Unit>): DnsResolver.Callback<Collection<InetAddress>> {
        return object : DnsResolver.Callback<Collection<InetAddress>> {
            @Suppress("ThrowableNotThrown")
            override fun onAnswer(answer: Collection<InetAddress>, rcode: Int) {
                if (rcode == 0) {
                    ctx.success(answer.mapNotNull { it?.hostAddress }.joinToString("\n"))
                } else {
                    ctx.errorCode(rcode)
                }
                continuation.resume(Unit)
            }

            override fun onError(error: DnsResolver.DnsException) {
                handleDnsResolverError(error, ctx, continuation)
            }
        }
    }

    @RequiresApi(Build.VERSION_CODES.Q)
    private fun handleDnsResolverError(error: DnsResolver.DnsException, ctx: ExchangeContext, continuation: kotlin.coroutines.Continuation<Unit>) {
        when (val cause = error.cause) {
            is ErrnoException -> {
                ctx.errnoCode(cause.errno)
                continuation.resume(Unit)
            }
            else -> continuation.tryResumeWithException(error)
        }
    }

    @RequiresApi(Build.VERSION_CODES.Q)
    private fun getDnsResolverType(network: String): Int {
        return when {
            network.endsWith("4") -> DnsResolver.TYPE_A
            network.endsWith("6") -> DnsResolver.TYPE_AAAA
            else -> DnsResolver.TYPE_A
        }
    }
}
