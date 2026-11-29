package com.hi2shark.hi2nw.service

import com.hi2shark.hi2nw.service.models.NotificationParams
import com.hi2shark.hi2nw.service.modules.NOTIFICATION_TICK_INTERVAL_MS
import com.hi2shark.hi2nw.service.modules.NotificationRender
import com.hi2shark.hi2nw.service.modules.NotificationTrigger
import com.hi2shark.hi2nw.service.modules.collectNotificationUpdates
import com.hi2shark.hi2nw.service.modules.toExtended
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.flow.MutableSharedFlow
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.launch
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.advanceTimeBy
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

@OptIn(ExperimentalCoroutinesApi::class)
class NotificationModuleTest {
    private class Harness(
        initialScreenOn: Boolean = true,
        initialSuspended: Boolean = false,
        initialNotificationsEnabled: Boolean = true,
        initialWhenMillis: Long = 1_000L,
    ) {
        val triggers = MutableSharedFlow<NotificationTrigger>(extraBufferCapacity = 16)
        val params = MutableStateFlow(NotificationParams(suspendedText = "挂起中…"))
        val suspended = MutableStateFlow(initialSuspended)
        val renders = mutableListOf<NotificationRender>()

        var screenOn = initialScreenOn
        var notificationsEnabled = initialNotificationsEnabled
        var speedText = idleSpeedText
        var speedReads = 0
        var speedResets = 0
        var clock = initialWhenMillis
        var updateShouldSucceed = true

        fun start(scope: TestScope) = scope.launch {
            val initialParams = params.value
            val initialSuspended = suspended.value
            val initialPosted = initialParams.toExtended(
                suspended = initialSuspended,
                readSpeed = { speedText },
            )
            collectNotificationUpdates(
                triggers = triggers,
                paramsFlow = params,
                suspendedFlow = suspended,
                initialParams = initialParams,
                initialSuspended = initialSuspended,
                initialPosted = initialPosted,
                initialWhenMillis = clock,
                isScreenOn = { screenOn },
                areNotificationsEnabled = { notificationsEnabled },
                readSpeed = {
                    speedReads++
                    speedText
                },
                resetSpeed = { speedResets++ },
                nowMillis = { clock },
                onUpdate = { render ->
                    renders.add(render)
                    updateShouldSucceed
                },
            )
        }
    }

    @Test
    fun `suspend and resume while screen is off update immediately without ticking`() = runTest {
        val harness = Harness(initialScreenOn = false, initialSuspended = true)
        val job = harness.start(this)
        runCurrent()
        assertTrue(harness.renders.isEmpty())

        harness.clock = 5_000L
        harness.suspended.value = false
        runCurrent()
        assertEquals(1, harness.renders.size)
        assertEquals(idleSpeedText, harness.renders[0].params.contentText)
        assertEquals(5_000L, harness.renders[0].whenMillis)
        assertEquals(1, harness.speedResets)

        harness.speedText = "1.0KB/s↑  2.0KB/s↓"
        advanceTimeBy(NOTIFICATION_TICK_INTERVAL_MS * 5)
        runCurrent()
        assertEquals(1, harness.renders.size)

        harness.clock = 9_000L
        harness.suspended.value = true
        runCurrent()
        assertEquals(2, harness.renders.size)
        assertEquals("挂起中…", harness.renders[1].params.contentText)
        assertEquals(9_000L, harness.renders[1].whenMillis)
        assertEquals(2, harness.speedResets)
        job.cancel()
    }

    @Test
    fun `screen off alone does not read speed or post an update`() = runTest {
        val harness = Harness(initialScreenOn = true, initialSuspended = false)
        val job = harness.start(this)
        runCurrent()

        harness.screenOn = false
        harness.triggers.tryEmit(NotificationTrigger.ScreenOff)
        runCurrent()
        assertTrue(harness.renders.isEmpty())
        assertEquals(0, harness.speedReads)

        harness.speedText = "5.0KB/s↑  0B/s↓"
        advanceTimeBy(NOTIFICATION_TICK_INTERVAL_MS * 3)
        runCurrent()
        assertTrue(harness.renders.isEmpty())
        assertEquals(0, harness.speedReads)
        job.cancel()
    }

    @Test
    fun `screen on and user present repost immediately even with identical text`() = runTest {
        val harness = Harness(initialScreenOn = false, initialSuspended = true)
        val job = harness.start(this)
        runCurrent()

        harness.clock = 5_000L
        harness.suspended.value = false
        runCurrent()
        assertEquals(1, harness.renders.size)

        harness.screenOn = true
        harness.triggers.tryEmit(NotificationTrigger.ScreenOn)
        runCurrent()
        assertEquals(2, harness.renders.size)
        assertEquals(idleSpeedText, harness.renders[1].params.contentText)
        assertEquals(5_000L, harness.renders[1].whenMillis)

        harness.triggers.tryEmit(NotificationTrigger.UserPresent)
        runCurrent()
        assertEquals(3, harness.renders.size)
        assertEquals(idleSpeedText, harness.renders[2].params.contentText)

        harness.speedText = "2.0KB/s↑  3.0KB/s↓"
        advanceTimeBy(NOTIFICATION_TICK_INTERVAL_MS)
        runCurrent()
        assertEquals(4, harness.renders.size)
        assertEquals("2.0KB/s↑  3.0KB/s↓", harness.renders[3].params.contentText)
        assertEquals(5_000L, harness.renders[3].whenMillis)
        job.cancel()
    }

    @Test
    fun `foreground refresh recovers when screen-on broadcast was missed`() = runTest {
        val harness = Harness(initialScreenOn = true, initialSuspended = false)
        val job = harness.start(this)
        runCurrent()

        harness.screenOn = false
        harness.triggers.tryEmit(NotificationTrigger.ScreenOff)
        runCurrent()

        harness.screenOn = true
        harness.speedText = "4.0KB/s↑  1.0KB/s↓"
        advanceTimeBy(NOTIFICATION_TICK_INTERVAL_MS * 3)
        runCurrent()
        assertTrue(harness.renders.isEmpty())

        harness.triggers.tryEmit(NotificationTrigger.ForegroundRefresh)
        runCurrent()
        assertEquals(1, harness.renders.size)
        assertEquals("4.0KB/s↑  1.0KB/s↓", harness.renders[0].params.contentText)

        harness.speedText = "8.0KB/s↑  2.0KB/s↓"
        advanceTimeBy(NOTIFICATION_TICK_INTERVAL_MS)
        runCurrent()
        assertEquals(2, harness.renders.size)
        assertEquals("8.0KB/s↑  2.0KB/s↓", harness.renders[1].params.contentText)
        job.cancel()
    }

    @Test
    fun `suspended service does not tick while screen is on`() = runTest {
        val harness = Harness(initialScreenOn = true, initialSuspended = true)
        val job = harness.start(this)
        runCurrent()

        advanceTimeBy(NOTIFICATION_TICK_INTERVAL_MS * 5)
        runCurrent()
        assertTrue(harness.renders.isEmpty())
        assertEquals(0, harness.speedReads)
        job.cancel()
    }

    @Test
    fun `failed notify does not stop the loop and retries on the next tick`() = runTest {
        val harness = Harness(initialScreenOn = true, initialSuspended = false)
        val job = harness.start(this)
        runCurrent()

        harness.updateShouldSucceed = false
        harness.speedText = "3.0KB/s↑  0B/s↓"
        advanceTimeBy(NOTIFICATION_TICK_INTERVAL_MS)
        runCurrent()
        assertEquals(1, harness.renders.size)

        harness.updateShouldSucceed = true
        advanceTimeBy(NOTIFICATION_TICK_INTERVAL_MS)
        runCurrent()
        assertEquals(2, harness.renders.size)

        advanceTimeBy(NOTIFICATION_TICK_INTERVAL_MS)
        runCurrent()
        assertEquals(2, harness.renders.size)
        job.cancel()
    }

    @Test
    fun `toggling onlyStatisticsProxy resets speed reader and updates immediately`() = runTest {
        val harness = Harness(initialScreenOn = true, initialSuspended = false)
        val job = harness.start(this)
        runCurrent()

        harness.params.value = harness.params.value.copy(onlyStatisticsProxy = true)
        runCurrent()
        assertEquals(1, harness.speedResets)
        assertEquals(1, harness.renders.size)
        job.cancel()
    }

    @Test
    fun `disabling notifications pauses updates and re-enabling reposts current state`() = runTest {
        val harness = Harness(initialScreenOn = true, initialSuspended = false)
        val job = harness.start(this)
        runCurrent()

        harness.notificationsEnabled = false
        harness.triggers.tryEmit(NotificationTrigger.PermissionChanged)
        runCurrent()

        harness.clock = 6_000L
        harness.suspended.value = true
        runCurrent()
        assertTrue(harness.renders.isEmpty())

        harness.notificationsEnabled = true
        harness.triggers.tryEmit(NotificationTrigger.PermissionChanged)
        runCurrent()
        assertEquals(1, harness.renders.size)
        assertEquals("挂起中…", harness.renders[0].params.contentText)
        assertEquals(6_000L, harness.renders[0].whenMillis)
        job.cancel()
    }
}
