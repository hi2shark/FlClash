package com.hi2shark.hi2nw.service

internal class WifiWatchSuspendController(
    private val suspendDelayMillis: Long = SUSPEND_DELAY_MILLIS,
    private val scheduler: (Long, () -> Unit) -> Cancellable,
    private val setWifiSuspended: (Boolean) -> Boolean,
    private val logger: (String) -> Unit = {},
    private val now: () -> Long = { System.nanoTime() / 1_000_000L },
) {
    fun interface Cancellable {
        fun cancel()
    }

    data class Status(
        val ssid: String?,
        val validated: Boolean,
        val wifiPresent: Boolean,
        val pendingSuspendDeadline: Long?,
    )

    private val lock = Any()
    private var suspendOnWifiSsids: Set<String> = emptySet()
    private var wifiNetworkObserved = false
    private var wifiSsid: String? = null
    private var wifiValidated = false
    private var wifiPresent = false
    private var wifiResolutionPending = false
    private var pendingSuspend: Cancellable? = null
    private var pendingResolutionFallback: Cancellable? = null
    private var pendingSuspendDeadline: Long? = null
    private var generation = 0
    private var lastRequestedSuspended: Boolean? = null
    private var forceResumed = false
    private var persistentForceResume = false

    fun currentStatus(): Status = synchronized(lock) {
        Status(wifiSsid, wifiValidated, wifiPresent, pendingSuspendDeadline)
    }

    fun updateSuspendOnWifiSsids(value: Set<String>) {
        val action = synchronized(lock) {
            suspendOnWifiSsids = value.toSet()
            if (forceResumed && !persistentForceResume &&
                (wifiSsid == null || !value.contains(wifiSsid))
            ) {
                forceResumed = false
                persistentForceResume = false
            }
            when {
                !wifiNetworkObserved -> null
                value.isEmpty() -> {
                    if (!persistentForceResume) forceResumed = false
                    cancelResolutionFallbackLocked()
                    wifiResolutionPending = false
                    evaluateLocked()
                }
                wifiResolutionPending -> null
                else -> evaluateLocked()
            }
        }
        action?.invoke()
    }

    fun updateWifiNetwork(ssid: String?, validated: Boolean, wifiPresent: Boolean) {
        val action = synchronized(lock) {
            wifiNetworkObserved = true
            if (forceResumed && !persistentForceResume &&
                (!wifiPresent || (ssid != null && !suspendOnWifiSsids.contains(ssid)))
            ) {
                forceResumed = false
            }
            if (ssid == null && wifiPresent) {
                val wasWifiPresent = this.wifiPresent
                this.wifiPresent = true
                if (wifiResolutionPending || (wifiSsid == null && wasWifiPresent)) {
                    return@synchronized null
                }
                wifiResolutionPending = true
                scheduleResolutionFallbackLocked()
                return@synchronized null
            }
            cancelResolutionFallbackLocked()
            wifiResolutionPending = false
            wifiSsid = ssid
            wifiValidated = validated
            this.wifiPresent = wifiPresent
            evaluateLocked()
        }
        action?.invoke()
    }

    fun forceResume(reason: String, persistent: Boolean = false) {
        val action = synchronized(lock) {
            val holdResume = persistent || isTrustedWifiLocked()
            if (forceResumed) {
                if (persistent && !persistentForceResume) {
                    persistentForceResume = true
                } else {
                    return@synchronized null
                }
            } else {
                forceResumed = holdResume
                persistentForceResume = holdResume && persistent
            }
            logger("WiFi-watch force resume hold=$holdResume persistent=$persistentForceResume: $reason")
            evaluateLocked()
        }
        action?.invoke()
    }

    fun clearForceResume(reason: String) {
        val action = synchronized(lock) {
            if (!forceResumed) return@synchronized null
            forceResumed = false
            persistentForceResume = false
            logger("WiFi-watch clear force resume: $reason")
            evaluateLocked()
        }
        action?.invoke()
    }

    fun cancel() {
        synchronized(lock) {
            cancelResolutionFallbackLocked()
            cancelPendingLocked()
            generation++
        }
    }

    private fun evaluateLocked(): (() -> Unit)? {
        val trusted = isTrustedWifiLocked()
        if (forceResumed || !trusted) {
            cancelResolutionFallbackLocked()
            cancelPendingLocked()
            generation++
            return requestSuspendedLocked(false)
        }
        if (pendingSuspend != null) return null
        cancelResolutionFallbackLocked()
        val currentGeneration = ++generation
        val deadline = now() + suspendDelayMillis
        pendingSuspendDeadline = deadline
        pendingSuspend = scheduler(suspendDelayMillis) {
            val action = synchronized(lock) {
                pendingSuspend = null
                pendingSuspendDeadline = null
                if (currentGeneration == generation && isTrustedWifiLocked()) {
                    requestSuspendedLocked(true)
                } else {
                    null
                }
            }
            action?.invoke()
        }
        return null
    }

    private fun requestSuspendedLocked(suspended: Boolean): (() -> Unit)? {
        if (lastRequestedSuspended == suspended) return null
        lastRequestedSuspended = suspended
        return { applySuspendedRequest(suspended) }
    }

    private fun applySuspendedRequest(suspended: Boolean) {
        var next = suspended
        while (true) {
            setWifiSuspended(next)
            val latest = synchronized(lock) {
                lastRequestedSuspended?.takeIf { it != next }
            } ?: return
            next = latest
        }
    }

    private fun scheduleResolutionFallbackLocked() {
        if (pendingResolutionFallback != null) return
        pendingResolutionFallback = scheduler(SSID_RESOLUTION_GRACE_MILLIS) {
            val action = synchronized(lock) {
                if (!wifiResolutionPending) {
                    pendingResolutionFallback = null
                    return@synchronized null
                }
                pendingResolutionFallback = null
                wifiResolutionPending = false
                wifiSsid = null
                wifiValidated = false
                if (!persistentForceResume) forceResumed = false
                generation++
                cancelPendingLocked()
                // Screen-off redaction is not a network loss: an existing suspend stays.
                if (lastRequestedSuspended == true) null else requestSuspendedLocked(false)
            }
            action?.invoke()
        }
    }

    private fun isTrustedWifiLocked(): Boolean {
        val ssid = wifiSsid ?: return false
        return wifiValidated && suspendOnWifiSsids.contains(ssid)
    }

    private fun cancelPendingLocked() {
        pendingSuspend?.cancel()
        pendingSuspend = null
        pendingSuspendDeadline = null
    }

    private fun cancelResolutionFallbackLocked() {
        pendingResolutionFallback?.cancel()
        pendingResolutionFallback = null
    }

    companion object {
        const val SUSPEND_DELAY_MILLIS = 5000L
        const val SSID_RESOLUTION_GRACE_MILLIS = 2000L
    }
}
