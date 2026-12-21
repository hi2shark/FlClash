package com.hi2shark.hi2nw.service

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class WifiWatchSuspendControllerTest {
    @Test
    fun trustedValidatedWifiSuspendsOnlyAfterStabilityDelay() {
        val scheduler = SuspendControllerScheduler()
        val events = mutableListOf<Boolean>()
        val controller = controller(scheduler, events)

        controller.updateSuspendOnWifiSsids(setOf("Home"))
        controller.updateWifiNetwork("Home", true, true)
        scheduler.advanceBy(WifiWatchSuspendController.SUSPEND_DELAY_MILLIS - 1)
        assertEquals(emptyList<Boolean>(), events)
        scheduler.advanceBy(1)
        assertEquals(listOf(true), events)
        assertNull(controller.currentStatus().pendingSuspendDeadline)
    }

    @Test
    fun unsafeWifiResumesImmediatelyAndCancelsPendingSuspend() {
        val scheduler = SuspendControllerScheduler()
        val events = mutableListOf<Boolean>()
        val controller = controller(scheduler, events)

        controller.updateSuspendOnWifiSsids(setOf("Home"))
        controller.updateWifiNetwork("Home", true, true)
        scheduler.advanceBy(WifiWatchSuspendController.SUSPEND_DELAY_MILLIS / 2)
        controller.updateWifiNetwork("Home", false, true)

        assertEquals(listOf(false), events)
        scheduler.advanceBy(WifiWatchSuspendController.SUSPEND_DELAY_MILLIS)
        assertEquals(listOf(false), events)
    }

    @Test
    fun trustedSsidUpdatesReevaluateCurrentWifiNetwork() {
        val scheduler = SuspendControllerScheduler()
        val events = mutableListOf<Boolean>()
        val controller = controller(scheduler, events)

        controller.updateWifiNetwork("Home", true, true)
        controller.updateSuspendOnWifiSsids(setOf("Home"))
        scheduler.advanceBy(WifiWatchSuspendController.SUSPEND_DELAY_MILLIS)
        assertEquals(listOf(false, true), events)
    }

    @Test
    fun wifiGoneResumesImmediately() {
        val scheduler = SuspendControllerScheduler()
        val events = mutableListOf<Boolean>()
        val controller = controller(scheduler, events)

        controller.updateSuspendOnWifiSsids(setOf("Home"))
        controller.updateWifiNetwork("Home", true, true)
        scheduler.advanceBy(WifiWatchSuspendController.SUSPEND_DELAY_MILLIS)
        controller.updateWifiNetwork(null, false, false)
        assertEquals(listOf(true, false), events)
    }

    @Test
    fun staleDelayedTaskDoesNotSuspendAfterWifiBecomesUnsafe() {
        val scheduler = SuspendControllerScheduler()
        val events = mutableListOf<Boolean>()
        val controller = controller(scheduler, events)

        controller.updateSuspendOnWifiSsids(setOf("Home"))
        controller.updateWifiNetwork("Home", true, true)
        controller.updateWifiNetwork("Cafe", true, true)
        scheduler.advanceBy(WifiWatchSuspendController.SUSPEND_DELAY_MILLIS)
        assertEquals(listOf(false), events)
    }

    @Test
    fun staleSuspendActionIsCorrectedAfterNewerResumeRequest() {
        val scheduler = SuspendControllerScheduler()
        val events = mutableListOf<Boolean>()
        var injectWifiLoss = true
        lateinit var controller: WifiWatchSuspendController
        controller = WifiWatchSuspendController(
            scheduler = scheduler::schedule,
            setWifiSuspended = { suspended ->
                if (suspended && injectWifiLoss) {
                    injectWifiLoss = false
                    controller.updateWifiNetwork(null, false, false)
                }
                events += suspended
                true
            },
            now = { scheduler.now },
        )

        controller.updateSuspendOnWifiSsids(setOf("Home"))
        controller.updateWifiNetwork("Home", true, true)
        scheduler.advanceBy(WifiWatchSuspendController.SUSPEND_DELAY_MILLIS)
        assertEquals(listOf(false, true, false), events)
    }

    @Test
    fun transientNullSsidBeforeSuspendFallsBackToActive() {
        val scheduler = SuspendControllerScheduler()
        val events = mutableListOf<Boolean>()
        val controller = controller(scheduler, events)

        controller.updateSuspendOnWifiSsids(setOf("Home"))
        controller.updateWifiNetwork(null, false, true)
        scheduler.advanceBy(WifiWatchSuspendController.SSID_RESOLUTION_GRACE_MILLIS)
        assertEquals(listOf(false), events)
        scheduler.advanceBy(WifiWatchSuspendController.SUSPEND_DELAY_MILLIS)
        assertEquals(listOf(false), events)
    }

    @Test
    fun screenOffRedactionKeepsAnExistingSuspend() {
        val scheduler = SuspendControllerScheduler()
        val events = mutableListOf<Boolean>()
        val controller = controller(scheduler, events)

        controller.updateSuspendOnWifiSsids(setOf("Home"))
        controller.updateWifiNetwork("Home", true, true)
        scheduler.advanceBy(WifiWatchSuspendController.SUSPEND_DELAY_MILLIS)
        controller.updateWifiNetwork(null, false, true)
        scheduler.advanceBy(WifiWatchSuspendController.SSID_RESOLUTION_GRACE_MILLIS)
        assertEquals(listOf(true), events)

        controller.updateWifiNetwork("Home", true, true)
        scheduler.advanceBy(WifiWatchSuspendController.SUSPEND_DELAY_MILLIS)
        assertEquals(listOf(true), events)
    }

    @Test
    fun namedUntrustedSsidAfterRedactionResumesImmediately() {
        val scheduler = SuspendControllerScheduler()
        val events = mutableListOf<Boolean>()
        val controller = controller(scheduler, events)

        controller.updateSuspendOnWifiSsids(setOf("Home"))
        controller.updateWifiNetwork("Home", true, true)
        scheduler.advanceBy(WifiWatchSuspendController.SUSPEND_DELAY_MILLIS)
        controller.updateWifiNetwork(null, false, true)
        controller.updateWifiNetwork("Cafe", true, true)
        assertEquals(listOf(true, false), events)
    }

    @Test
    fun redactionThenWifiGoneResumesImmediately() {
        val scheduler = SuspendControllerScheduler()
        val events = mutableListOf<Boolean>()
        val controller = controller(scheduler, events)

        controller.updateSuspendOnWifiSsids(setOf("Home"))
        controller.updateWifiNetwork("Home", true, true)
        scheduler.advanceBy(WifiWatchSuspendController.SUSPEND_DELAY_MILLIS)
        controller.updateWifiNetwork(null, false, true)
        controller.updateWifiNetwork(null, false, false)
        assertEquals(listOf(true, false), events)
    }

    @Test
    fun trustedUpdatesDoNotResetPendingSuspendDeadline() {
        val scheduler = SuspendControllerScheduler()
        val events = mutableListOf<Boolean>()
        val controller = controller(scheduler, events)

        controller.updateSuspendOnWifiSsids(setOf("Home"))
        controller.updateWifiNetwork("Home", true, true)
        scheduler.advanceBy(WifiWatchSuspendController.SUSPEND_DELAY_MILLIS / 2)
        val deadline = controller.currentStatus().pendingSuspendDeadline
        controller.updateWifiNetwork("Home", true, true)
        assertEquals(deadline, controller.currentStatus().pendingSuspendDeadline)
        scheduler.advanceBy(WifiWatchSuspendController.SUSPEND_DELAY_MILLIS / 2)
        assertEquals(listOf(true), events)
    }

    @Test
    fun clearingSuspendOnSsidsCancelsPendingSuspendAndResumes() {
        val scheduler = SuspendControllerScheduler()
        val events = mutableListOf<Boolean>()
        val controller = controller(scheduler, events)

        controller.updateSuspendOnWifiSsids(setOf("Home"))
        controller.updateWifiNetwork("Home", true, true)
        controller.updateSuspendOnWifiSsids(emptySet())
        scheduler.advanceBy(WifiWatchSuspendController.SUSPEND_DELAY_MILLIS)
        assertEquals(listOf(false), events)
    }

    @Test
    fun clearingSuspendOnSsidsResumesDuringSsidResolution() {
        val scheduler = SuspendControllerScheduler()
        val events = mutableListOf<Boolean>()
        val controller = controller(scheduler, events)

        controller.updateSuspendOnWifiSsids(setOf("Home"))
        controller.updateWifiNetwork("Home", true, true)
        scheduler.advanceBy(WifiWatchSuspendController.SUSPEND_DELAY_MILLIS)
        controller.updateWifiNetwork(null, false, true)
        controller.updateSuspendOnWifiSsids(emptySet())
        scheduler.advanceBy(WifiWatchSuspendController.SSID_RESOLUTION_GRACE_MILLIS)
        assertEquals(listOf(true, false), events)
    }

    @Test
    fun cellularForceResumeCancelsPendingSuspendAndSurvivesTrustedUpdates() {
        val scheduler = SuspendControllerScheduler()
        val events = mutableListOf<Boolean>()
        val controller = controller(scheduler, events)

        controller.updateSuspendOnWifiSsids(setOf("Home"))
        controller.updateWifiNetwork("Home", true, true)
        controller.forceResume("Cellular", persistent = true)
        controller.updateWifiNetwork("Home", true, true)
        scheduler.advanceBy(WifiWatchSuspendController.SUSPEND_DELAY_MILLIS)
        assertEquals(listOf(false), events)

        controller.clearForceResume("WiFi")
        scheduler.advanceBy(WifiWatchSuspendController.SUSPEND_DELAY_MILLIS)
        assertEquals(listOf(false, true), events)
    }

    @Test
    fun temporaryForceResumeClearsAfterWifiLeavesTrustedNetwork() {
        val scheduler = SuspendControllerScheduler()
        val events = mutableListOf<Boolean>()
        val controller = controller(scheduler, events)

        controller.updateSuspendOnWifiSsids(setOf("Home"))
        controller.updateWifiNetwork("Home", true, true)
        scheduler.advanceBy(WifiWatchSuspendController.SUSPEND_DELAY_MILLIS)
        controller.forceResume("Cellular")
        controller.updateWifiNetwork("Home", true, true)
        assertEquals(listOf(true, false), events)

        controller.updateWifiNetwork("Cafe", true, true)
        controller.updateWifiNetwork("Home", true, true)
        scheduler.advanceBy(WifiWatchSuspendController.SUSPEND_DELAY_MILLIS)
        assertEquals(listOf(true, false, true), events)
    }

    private fun controller(
        scheduler: SuspendControllerScheduler,
        events: MutableList<Boolean>,
    ): WifiWatchSuspendController = WifiWatchSuspendController(
        scheduler = scheduler::schedule,
        setWifiSuspended = { events += it; true },
        now = { scheduler.now },
    )
}

private class SuspendControllerScheduler {
    var now = 0L
        private set
    private val tasks = mutableListOf<Task>()

    fun schedule(delayMillis: Long, action: () -> Unit): WifiWatchSuspendController.Cancellable {
        val task = Task(now + delayMillis, action)
        tasks += task
        return object : WifiWatchSuspendController.Cancellable {
            override fun cancel() {
                task.cancelled = true
            }
        }
    }

    fun advanceBy(millis: Long) {
        now += millis
        val ready = tasks.filter { it.dueAt <= now }.sortedBy { it.dueAt }.toList()
        tasks.removeAll(ready.toSet())
        ready.filterNot { it.cancelled }.forEach { it.action() }
    }

    private data class Task(
        val dueAt: Long,
        val action: () -> Unit,
        var cancelled: Boolean = false,
    )
}
