package com.hi2shark.hi2nw.plugins

import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import android.os.Handler
import android.os.Looper
import com.hi2shark.hi2nw.common.GlobalState

internal data class DefaultNetworkSnapshot<K>(
    val network: K?,
    val wifi: Boolean,
    val cellular: Boolean,
    val vpn: Boolean,
) {
    fun toEventMap(): Map<String, Boolean> = mapOf(
        "wifi" to wifi,
        "vpn" to vpn,
    )

    companion object {
        fun <K> offline(): DefaultNetworkSnapshot<K> = DefaultNetworkSnapshot(
            network = null,
            wifi = false,
            cellular = false,
            vpn = false,
        )
    }
}

internal class DefaultNetworkChangeFilter<K> {
    private var current: DefaultNetworkSnapshot<K> = DefaultNetworkSnapshot.offline()
    private var lastReported: DefaultNetworkSnapshot<K>? = null

    fun seed(snapshot: DefaultNetworkSnapshot<K>) {
        current = snapshot
        lastReported = null
    }

    fun onAvailable(network: K): Boolean = current.network != network

    fun onCapabilities(snapshot: DefaultNetworkSnapshot<K>): Boolean {
        if (snapshot == current) return false
        current = snapshot
        return true
    }

    fun onLost(network: K): Boolean {
        if (current.network != network) return false
        current = DefaultNetworkSnapshot.offline()
        return true
    }

    fun consumeReport(): Map<String, Boolean>? {
        if (current == lastReported) return null
        lastReported = current
        return current.toEventMap()
    }

    fun reset() {
        current = DefaultNetworkSnapshot.offline()
        lastReported = null
    }
}

// `activeNetwork` can name the previous default for seconds after the callbacks moved on.
class DefaultNetworkWatcher(
    private val connectivity: ConnectivityManager,
    private val onChanged: (Map<String, Boolean>) -> Unit,
) {
    private val handler = Handler(Looper.getMainLooper())
    private val filter = DefaultNetworkChangeFilter<Network>()
    private var activeCallback: ConnectivityManager.NetworkCallback? = null
    private var started = false
    private var session = 0L

    private val report = Runnable {
        if (!started) return@Runnable
        filter.consumeReport()?.let(onChanged)
    }

    fun start() {
        if (started) return
        started = true
        val token = ++session
        val initial = connectivity.activeNetwork?.let { network ->
            connectivity.getNetworkCapabilities(network)?.let { caps ->
                snapshotOf(network, caps)
            }
        } ?: DefaultNetworkSnapshot.offline()
        filter.seed(initial)
        val callback = createCallback(token)
        runCatching { connectivity.registerDefaultNetworkCallback(callback) }
            .onSuccess { activeCallback = callback }
            .onFailure { error -> GlobalState.log("Unable to watch the default network: $error") }
        handler.post(report)
    }

    fun stop() {
        if (!started) return
        started = false
        session++
        activeCallback?.let { callback ->
            activeCallback = null
            runCatching { connectivity.unregisterNetworkCallback(callback) }
        }
        handler.removeCallbacksAndMessages(null)
        filter.reset()
    }

    private fun createCallback(token: Long) = object : ConnectivityManager.NetworkCallback() {
        override fun onAvailable(network: Network) {
            dispatch(token) {
                if (filter.onAvailable(network)) schedule()
            }
        }

        override fun onCapabilitiesChanged(network: Network, capabilities: NetworkCapabilities) {
            val snapshot = snapshotOf(network, capabilities)
            dispatch(token) {
                if (filter.onCapabilities(snapshot)) schedule()
            }
        }

        override fun onLost(network: Network) {
            dispatch(token) {
                if (filter.onLost(network)) schedule()
            }
        }
    }

    private fun dispatch(token: Long, action: () -> Unit) {
        handler.post {
            if (!started || session != token) return@post
            action()
        }
    }

    private fun schedule() {
        handler.removeCallbacks(report)
        handler.postDelayed(report, SETTLE_MILLIS)
    }

    private fun snapshotOf(
        network: Network,
        capabilities: NetworkCapabilities,
    ): DefaultNetworkSnapshot<Network> {
        fun has(transport: Int) = capabilities.hasTransport(transport)
        return DefaultNetworkSnapshot(
            network = network,
            wifi = has(NetworkCapabilities.TRANSPORT_WIFI) ||
                has(NetworkCapabilities.TRANSPORT_WIFI_AWARE),
            cellular = has(NetworkCapabilities.TRANSPORT_CELLULAR),
            vpn = has(NetworkCapabilities.TRANSPORT_VPN),
        )
    }
}

private const val SETTLE_MILLIS = 500L
