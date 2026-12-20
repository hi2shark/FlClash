package com.hi2shark.hi2nw.service

internal class WifiWatchResumeRetry(
    private val delaysMillis: List<Long> = DEFAULT_DELAYS_MILLIS,
    private val scheduler: (Long, () -> Unit) -> WifiWatchSuspendController.Cancellable,
    private val applySuspended: (Boolean) -> Boolean,
    private val onAttemptFinished: () -> Unit = {},
    private val logger: (String) -> Unit = {},
) {
    private val lock = Any()
    private var pendingRetry: WifiWatchSuspendController.Cancellable? = null
    private var attemptIndex = 0
    private var generation = 0
    private var needsResumeFlag = false

    val needsResume: Boolean
        get() = synchronized(lock) { needsResumeFlag }

    fun apply(suspended: Boolean): Boolean {
        val result = synchronized(lock) {
            cancelRetryLocked()
            val applied = runCatching { applySuspended(suspended) }.getOrDefault(false)
            if (!suspended && !applied) {
                needsResumeFlag = true
                scheduleNextRetryLocked()
            } else {
                needsResumeFlag = false
                attemptIndex = 0
            }
            applied
        }
        onAttemptFinished()
        return result
    }

    fun reconcileIfNeeded() {
        val shouldApply = synchronized(lock) {
            if (!needsResumeFlag || (pendingRetry != null && attemptIndex != 0)) {
                false
            } else {
                cancelRetryLocked()
                true
            }
        }
        if (shouldApply) apply(false)
    }

    fun cancel(reason: String) {
        synchronized(lock) {
            cancelRetryLocked()
            needsResumeFlag = false
            logger("WiFi-watch resume retry cancelled: $reason")
        }
    }

    private fun scheduleNextRetryLocked() {
        if (attemptIndex >= delaysMillis.size) {
            logger("WiFi-watch resume retry exhausted; waiting for a network event")
            pendingRetry = null
            attemptIndex = 0
            return
        }
        val delay = delaysMillis[attemptIndex]
        val attempt = ++attemptIndex
        val currentGeneration = ++generation
        pendingRetry = scheduler(delay) {
            val notify = synchronized(lock) {
                if (currentGeneration != generation) return@synchronized false
                pendingRetry = null
                val applied = runCatching { applySuspended(false) }.getOrDefault(false)
                if (applied) {
                    needsResumeFlag = false
                    attemptIndex = 0
                } else {
                    scheduleNextRetryLocked()
                }
                true
            }
            if (notify) onAttemptFinished()
        }
    }

    private fun cancelRetryLocked() {
        pendingRetry?.cancel()
        pendingRetry = null
        generation++
        attemptIndex = 0
    }

    companion object {
        val DEFAULT_DELAYS_MILLIS = listOf(500L, 1500L, 3000L)
    }
}
