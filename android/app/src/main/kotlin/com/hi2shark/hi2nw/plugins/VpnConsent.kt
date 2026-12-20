package com.hi2shark.hi2nw.plugins

import com.hi2shark.hi2nw.VpnConsentRequest

internal enum class VpnPreparation {
    GRANTED,
    SHOWN,
    UNAVAILABLE,
}

/** Main thread only; one dialog at a time, and the newest waiting request goes next. */
internal class VpnConsent(private val prepare: () -> VpnPreparation) {
    private var asked: VpnConsentRequest? = null
    private var waiting: VpnConsentRequest? = null

    fun request(request: VpnConsentRequest) {
        if (!request.isLive) return
        if (asked != null) {
            waiting = request
            return
        }
        when (prepare()) {
            VpnPreparation.GRANTED -> request.settle(true)
            VpnPreparation.SHOWN -> asked = request
            VpnPreparation.UNAVAILABLE -> request.settle(false)
        }
    }

    fun onResult(granted: Boolean) {
        val answered = asked ?: return
        asked = null
        answered.settle(granted)
        waiting?.also { waiting = null }?.let(::request)
    }

    fun cancelAll() {
        val abandoned = listOfNotNull(asked, waiting)
        asked = null
        waiting = null
        abandoned.forEach { it.settle(false) }
    }
}
