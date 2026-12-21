package com.hi2shark.hi2nw.common

/** Atomically replaces or clears the slot; callbacks run outside the lock. */
class PendingCallback<T> {
    private val lock = Any()
    private var callback: ((T) -> Unit)? = null

    val isPending: Boolean
        get() = synchronized(lock) { callback != null }

    fun replace(next: (T) -> Unit, supersededValue: T) {
        val superseded = synchronized(lock) {
            val current = callback
            callback = next
            current
        }
        superseded?.invoke(supersededValue)
    }

    fun resolve(value: T) {
        val current = synchronized(lock) {
            val current = callback ?: return
            callback = null
            current
        }
        current(value)
    }

    fun cancel(target: (T) -> Unit) {
        synchronized(lock) {
            if (callback === target) {
                callback = null
            }
        }
    }
}
