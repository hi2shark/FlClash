package com.hi2shark.hi2nw.service.modules

import android.Manifest
import android.app.Service
import android.content.Context
import android.content.pm.PackageManager
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import android.net.NetworkRequest
import android.net.wifi.WifiInfo
import android.net.wifi.WifiManager
import android.os.Build
import android.os.PowerManager
import android.os.SystemClock
import androidx.core.content.ContextCompat
import androidx.core.content.getSystemService
import com.hi2shark.hi2nw.common.GlobalState
import com.hi2shark.hi2nw.service.ManagedService
import com.hi2shark.hi2nw.service.NetworkObserver
import com.hi2shark.hi2nw.service.ServiceConfig
import com.hi2shark.hi2nw.service.WifiNetworkCandidate
import com.hi2shark.hi2nw.service.WifiNetworkSelectionSource
import com.hi2shark.hi2nw.service.WifiWatchResumeRetry
import com.hi2shark.hi2nw.service.WifiWatchRssi
import com.hi2shark.hi2nw.service.WifiWatchState
import com.hi2shark.hi2nw.service.WifiWatchSuspendController
import com.hi2shark.hi2nw.service.selectWifiNetwork
import kotlinx.coroutines.CoroutineExceptionHandler
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import java.util.concurrent.atomic.AtomicBoolean

internal class WifiWatchModule(
    private val service: Service,
    private val onSuspendRequest: (Boolean) -> Boolean,
    private val onStateChanged: () -> Unit = {},
) : ServiceModule {
    @OptIn(ExperimentalCoroutinesApi::class)
    private val scope = CoroutineScope(
        SupervisorJob() + Dispatchers.Default.limitedParallelism(1) +
            CoroutineExceptionHandler { _, error -> GlobalState.log("WiFi-watch coroutine failed: $error") },
    )
    private val connectivity by lazy { service.getSystemService<ConnectivityManager>() }
    private val wifiManager by lazy {
        service.applicationContext.getSystemService(Context.WIFI_SERVICE) as? WifiManager
    }
    private val isOwnVpnService = (service as? ManagedService)?.isVpn == true
    private val wakeLock by lazy {
        (service.applicationContext.getSystemService(Context.POWER_SERVICE) as? PowerManager)
            ?.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "HI2NW:WifiWatch")
            ?.apply { setReferenceCounted(false) }
    }
    private val wakeLockLock = Any()
    private var activeWakeLocks = 0
    private var wakeLockDeadline = 0L

    private val resumeRetry = WifiWatchResumeRetry(
        scheduler = ::schedule,
        applySuspended = onSuspendRequest,
        onAttemptFinished = onStateChanged,
        logger = { GlobalState.log("WiFi-watch $it") },
    )
    private val controller = WifiWatchSuspendController(
        scheduler = ::schedule,
        setWifiSuspended = onSuspendRequest,
        logger = { GlobalState.log("WiFi-watch $it") },
        now = SystemClock::elapsedRealtime,
    )
    private val wifiNetworksLock = Any()
    private val wifiNetworks = linkedMapOf<Network, WifiNetworkStatus>()
    private var lastPublishedStatus: WifiNetworkStatus? = null
    private var lastRssiTrusted = false
    private var started = false
    private var watching = false
    private val wifiCallback = createWifiNetworkCallback()
    private val networkObserverListener: () -> Unit = {
        scope.launch { reconcilePhysicalDefault() }
    }

    override fun start() {
        if (started) return
        started = true
        scope.launch {
            ServiceConfig.suspendOnWifiSsids.collect { ssids ->
                controller.updateSuspendOnWifiSsids(ssids)
                if (ssids.isEmpty()) stopWatching("suspend SSID list cleared") else startWatching()
                onStateChanged()
            }
        }
    }

    private fun startWatching() {
        if (watching) return
        watching = true
        NetworkObserver.start()
        NetworkObserver.addListener(networkObserverListener)
        val manager = connectivity
        if (manager == null) {
            controller.updateWifiNetwork(null, false, false)
            return
        }
        runCatching { manager.registerNetworkCallback(wifiNetworkRequest, wifiCallback) }
            .onFailure {
                GlobalState.log("WiFi-watch registerNetworkCallback failed: ${it.message}")
                controller.updateWifiNetwork(null, false, false)
        }
        scope.launch { updateKnownWifiNetworks(manager) }
        scope.launch { reconcilePhysicalDefault() }
    }

    private fun stopWatching(reason: String) {
        if (!watching) return
        watching = false
        resumeRetry.cancel(reason)
        controller.cancel()
        NetworkObserver.removeListener(networkObserverListener)
        runCatching { connectivity?.unregisterNetworkCallback(wifiCallback) }
        synchronized(wifiNetworksLock) {
            wifiNetworks.clear()
            lastPublishedStatus = null
        }
        lastRssiTrusted = false
        releaseAllWakeLocks()
        controller.updateWifiNetwork(null, false, false)
    }

    override fun stop() {
        if (!started) return
        started = false
        stopWatching("module stopped")
        scope.cancel()
    }

    fun currentState(suspended: Boolean): WifiWatchState {
        val controllerStatus = controller.currentStatus()
        val status = synchronized(wifiNetworksLock) { lastPublishedStatus }
        val fallback = if (status != null && status.rssi == null && hasLocationPermission()) {
            readWifiManagerSnapshot()
        } else {
            null
        }
        return WifiWatchState(
            ssid = controllerStatus.ssid ?: status?.ssid ?: fallback?.first,
            rssi = status?.rssi ?: fallback?.second,
            validated = controllerStatus.validated,
            wifiPresent = controllerStatus.wifiPresent,
            suspended = suspended,
            pendingSuspendDeadline = controllerStatus.pendingSuspendDeadline,
        )
    }

    private val wifiNetworkRequest = NetworkRequest.Builder()
        .addTransportType(NetworkCapabilities.TRANSPORT_WIFI)
        .build()

    private fun createWifiNetworkCallback(): ConnectivityManager.NetworkCallback {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            return object : ConnectivityManager.NetworkCallback(
                ConnectivityManager.NetworkCallback.FLAG_INCLUDE_LOCATION_INFO,
            ) {
                override fun onAvailable(network: Network) = publishAsync {
                    markWifiNetworkAvailable(network)
                }

                override fun onCapabilitiesChanged(
                    network: Network,
                    networkCapabilities: NetworkCapabilities,
                ) = publishAsync { updateWifiNetwork(network, networkCapabilities) }

                override fun onLost(network: Network) = publishAsync { removeWifiNetwork(network) }

                override fun onUnavailable() = publishAsync { clearWifiNetworks() }
            }
        }
        return object : ConnectivityManager.NetworkCallback() {
            override fun onAvailable(network: Network) = publishAsync {
                markWifiNetworkAvailable(network)
            }

            override fun onCapabilitiesChanged(
                network: Network,
                networkCapabilities: NetworkCapabilities,
            ) = publishAsync { updateWifiNetwork(network, networkCapabilities) }

            override fun onLost(network: Network) = publishAsync { removeWifiNetwork(network) }

            override fun onUnavailable() = publishAsync { clearWifiNetworks() }
        }
    }

    private fun publishAsync(action: () -> Unit) {
        scope.launch { action() }
    }

    private fun reconcilePhysicalDefault() {
        val physical = NetworkObserver.physical
        if (physical == null) {
            controller.forceResume("physical default network unavailable", persistent = true)
        } else {
            controller.clearForceResume("physical default network available")
            val capabilities = connectivity?.getNetworkCapabilities(physical.network)
            if (capabilities?.hasTransport(NetworkCapabilities.TRANSPORT_CELLULAR) == true) {
                controller.forceResume("physical default network is Cellular", persistent = true)
            }
        }
        publishCurrentWifi()
    }

    @Suppress("DEPRECATION")
    private fun updateKnownWifiNetworks(manager: ConnectivityManager) {
        val statuses = manager.allNetworks.mapNotNull { network ->
            manager.getNetworkCapabilities(network)?.wifiNetworkStatus()?.let { network to it }
        }
        synchronized(wifiNetworksLock) {
            wifiNetworks.clear()
            wifiNetworks.putAll(statuses)
        }
        publishCurrentWifi()
    }

    private fun markWifiNetworkAvailable(network: Network) {
        synchronized(wifiNetworksLock) {
            wifiNetworks.putIfAbsent(network, WifiNetworkStatus(null, null, false))
        }
        publishCurrentWifi()
    }

    private fun updateWifiNetwork(network: Network, capabilities: NetworkCapabilities?) {
        val status = capabilities.wifiNetworkStatus()
        synchronized(wifiNetworksLock) {
            if (status == null) wifiNetworks.remove(network) else wifiNetworks[network] = status
        }
        publishCurrentWifi()
    }

    private fun removeWifiNetwork(network: Network) {
        synchronized(wifiNetworksLock) { wifiNetworks.remove(network) }
        publishCurrentWifi()
    }

    private fun clearWifiNetworks() {
        synchronized(wifiNetworksLock) { wifiNetworks.clear() }
        publishCurrentWifi()
    }

    private fun publishCurrentWifi() {
        val verdict = wifiVerdict()
        val selected = synchronized(wifiNetworksLock) { currentWifiStatusLocked(verdict) }
        val trusted = when {
            selected == null -> false.also { lastRssiTrusted = false }
            verdict == WifiVerdict.SystemValidated -> selected.systemValidated.also {
                lastRssiTrusted = false
            }
            else -> WifiWatchRssi.isTrusted(selected.rssi, lastRssiTrusted).also {
                lastRssiTrusted = it
            }
        }
        synchronized(wifiNetworksLock) { lastPublishedStatus = selected }
        controller.updateWifiNetwork(selected?.ssid, trusted, selected != null)
        if (resumeRetry.needsResume) resumeRetry.reconcileIfNeeded()
        onStateChanged()
    }

    private fun currentWifiStatusLocked(verdict: WifiVerdict): WifiNetworkStatus? {
        val physical = NetworkObserver.physical
        val preferred = physical?.network?.takeIf { network ->
            connectivity?.getNetworkCapabilities(network)
                ?.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) == true
        }
        val fallback = if (preferred == null && wifiNetworks.isNotEmpty() && hasLocationPermission()) {
            readWifiManagerSnapshot()?.takeIf { it.first != null }?.let { (ssid, rssi) ->
                WifiNetworkStatus(ssid, rssi, false)
            }
        } else {
            null
        }
        val selection = selectWifiNetwork(
            candidates = wifiNetworks.map { (network, status) ->
                WifiNetworkCandidate(network, status.ssid, status.isTrusted(verdict))
            },
            preferredKey = preferred,
            fallbackSsid = fallback?.ssid,
        )
        val selected = selection.key?.let(wifiNetworks::get)
        return when (selection.source) {
            WifiNetworkSelectionSource.PREFERRED_PENDING -> null
            WifiNetworkSelectionSource.FALLBACK_ONLY -> fallback
            WifiNetworkSelectionSource.PREFERRED,
            WifiNetworkSelectionSource.FALLBACK_MATCH
            -> if (selected?.rssi == null && fallback?.ssid == selected?.ssid) {
                selected?.copy(rssi = fallback?.rssi)
            } else {
                selected
            }
            WifiNetworkSelectionSource.TRUSTED,
            WifiNetworkSelectionSource.FIRST,
            -> selected
            WifiNetworkSelectionSource.NONE -> null
        }
    }

    private fun wifiVerdict(): WifiVerdict {
        val manager = connectivity ?: return WifiVerdict.SystemValidated
        val active = manager.activeNetwork ?: return WifiVerdict.SystemValidated
        val ownVpn = manager.getNetworkCapabilities(active)
            ?.hasTransport(NetworkCapabilities.TRANSPORT_VPN) == true
        return if (isOwnVpnService && ownVpn) WifiVerdict.Rssi else WifiVerdict.SystemValidated
    }

    private fun NetworkCapabilities?.wifiNetworkStatus(): WifiNetworkStatus? {
        if (this == null || !hasTransport(NetworkCapabilities.TRANSPORT_WIFI)) return null
        val info = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            transportInfo as? WifiInfo
        } else if (hasLocationPermission()) {
            @Suppress("DEPRECATION")
            wifiManager?.connectionInfo
        } else {
            null
        }
        return WifiNetworkStatus(
            ssid = normalizeSsid(info?.ssid),
            rssi = info?.rssi?.takeIf { it != INVALID_RSSI } ?: signalStrengthOrNull(),
            systemValidated = hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED),
        )
    }

    private fun NetworkCapabilities.signalStrengthOrNull(): Int? =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            signalStrength.takeIf { it != NetworkCapabilities.SIGNAL_STRENGTH_UNSPECIFIED }
        } else {
            null
        }

    @Suppress("DEPRECATION")
    private fun readWifiManagerSnapshot(): Pair<String?, Int?>? {
        if (!hasLocationPermission()) return null
        val info = runCatching { wifiManager?.connectionInfo }.getOrNull() ?: return null
        return normalizeSsid(info.ssid) to info.rssi.takeIf { it != INVALID_RSSI }
    }

    private fun hasLocationPermission(): Boolean {
        val fine = ContextCompat.checkSelfPermission(service, Manifest.permission.ACCESS_FINE_LOCATION) ==
            PackageManager.PERMISSION_GRANTED
        val coarse = Build.VERSION.SDK_INT < Build.VERSION_CODES.Q &&
            ContextCompat.checkSelfPermission(service, Manifest.permission.ACCESS_COARSE_LOCATION) ==
            PackageManager.PERMISSION_GRANTED
        return fine || coarse
    }

    private fun normalizeSsid(ssid: String?): String? = ssid
        ?.takeIf { it.isNotEmpty() && it != WifiManager.UNKNOWN_SSID && it != "0x" }
        ?.removeSurrounding("\"")

    private fun schedule(delayMillis: Long, action: () -> Unit): WifiWatchSuspendController.Cancellable {
        acquireWakeLock(delayMillis + WAKE_LOCK_MARGIN_MILLIS)
        val released = AtomicBoolean(false)
        val releaseOnce = {
            if (released.compareAndSet(false, true)) releaseWakeLock()
        }
        val job = scope.launch {
            try {
                delay(delayMillis)
                action()
            } finally {
                releaseOnce()
            }
        }
        return WifiWatchSuspendController.Cancellable {
            job.cancel()
            releaseOnce()
        }
    }

    private fun acquireWakeLock(timeoutMillis: Long) {
        synchronized(wakeLockLock) {
            activeWakeLocks++
            val deadline = SystemClock.elapsedRealtime() + timeoutMillis
            val lock = wakeLock ?: return
            if (!lock.isHeld || deadline > wakeLockDeadline) {
                wakeLockDeadline = deadline
                runCatching { lock.acquire(timeoutMillis) }
            }
        }
    }

    private fun releaseWakeLock() {
        synchronized(wakeLockLock) {
            activeWakeLocks = (activeWakeLocks - 1).coerceAtLeast(0)
            if (activeWakeLocks == 0) {
                wakeLockDeadline = 0L
                runCatching { if (wakeLock?.isHeld == true) wakeLock?.release() }
            }
        }
    }

    private fun releaseAllWakeLocks() {
        synchronized(wakeLockLock) {
            activeWakeLocks = 0
            wakeLockDeadline = 0L
            runCatching { if (wakeLock?.isHeld == true) wakeLock?.release() }
        }
    }

    private data class WifiNetworkStatus(
        val ssid: String?,
        val rssi: Int?,
        val systemValidated: Boolean,
    )

    private enum class WifiVerdict { SystemValidated, Rssi }

    private fun WifiNetworkStatus.isTrusted(verdict: WifiVerdict): Boolean = when (verdict) {
        WifiVerdict.SystemValidated -> systemValidated
        WifiVerdict.Rssi -> WifiWatchRssi.isTrusted(rssi, lastRssiTrusted)
    }

    companion object {
        private const val INVALID_RSSI = -127
        private const val WAKE_LOCK_MARGIN_MILLIS = 1000L
    }
}
