package com.hi2shark.hi2nw.service

import org.junit.Assert.assertEquals
import org.junit.Test

class UnderlyingNetworkTrackerTest {
    @Test
    fun `first null update is applied and duplicates are suppressed`() {
        val updates = mutableListOf<String?>()
        val tracker = UnderlyingNetworkTracker<String>({ updates += it; true })
        tracker.start()

        tracker.update(null)
        tracker.update(null)
        tracker.update("wifi")
        tracker.update("wifi")

        assertEquals(listOf(null, "wifi"), updates)
    }

    @Test
    fun `a rejected update is retried on the next callback`() {
        val updates = mutableListOf<String?>()
        var accepted = false
        val tracker = UnderlyingNetworkTracker<String>({ updates += it; accepted })
        tracker.start()

        tracker.update("wifi")
        accepted = true
        tracker.update("wifi")
        tracker.update("wifi")

        assertEquals(listOf("wifi", "wifi"), updates)
    }

    @Test
    fun `a stopped tracker ignores late callbacks and restart applies again`() {
        val updates = mutableListOf<String?>()
        val tracker = UnderlyingNetworkTracker<String>({ updates += it; true })
        tracker.start()
        tracker.update("wifi")
        tracker.stop()
        tracker.update("cell")
        tracker.start()
        tracker.update(null)

        assertEquals(listOf("wifi", null), updates)
    }
}
