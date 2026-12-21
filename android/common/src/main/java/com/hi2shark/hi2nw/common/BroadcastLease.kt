package com.hi2shark.hi2nw.common

import java.util.concurrent.atomic.AtomicBoolean

/** Releases the broadcast once without cancelling or redefining its work. */
class BroadcastLease(private val release: () -> Unit) {
    private val released = AtomicBoolean(false)

    val isReleased: Boolean
        get() = released.get()

    fun release(onRelease: () -> Unit = {}): Boolean {
        if (!released.compareAndSet(false, true)) {
            return false
        }
        try {
            onRelease()
        } finally {
            release.invoke()
        }
        return true
    }
}
