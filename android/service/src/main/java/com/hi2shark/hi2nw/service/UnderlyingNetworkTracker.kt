package com.hi2shark.hi2nw.service

internal class UnderlyingNetworkTracker<T>(private val apply: (T?) -> Boolean) {
    private var active = false
    private var applied = false
    private var current: T? = null

    fun start() {
        active = true
        applied = false
        current = null
    }

    fun stop() {
        active = false
        applied = false
        current = null
    }

    fun update(network: T?) {
        if (!active || applied && current == network) return
        if (apply(network)) {
            current = network
            applied = true
        }
    }
}
