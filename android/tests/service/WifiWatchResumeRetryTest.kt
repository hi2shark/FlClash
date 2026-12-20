package com.hi2shark.hi2nw.service

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class WifiWatchResumeRetryTest {
    @Test
    fun successfulResumeDoesNotScheduleRetry() {
        val scheduler = ResumeRetryScheduler()
        val applied = mutableListOf<Boolean>()
        val retry = WifiWatchResumeRetry(scheduler = scheduler::schedule, applySuspended = {
            applied += it
            true
        })

        assertTrue(retry.apply(false))
        scheduler.advanceBy(30_000)
        assertEquals(listOf(false), applied)
        assertFalse(retry.needsResume)
    }

    @Test
    fun failedResumeRetriesUntilSuccess() {
        val scheduler = ResumeRetryScheduler()
        val applied = mutableListOf<Boolean>()
        var calls = 0
        val retry = WifiWatchResumeRetry(scheduler = scheduler::schedule, applySuspended = {
            applied += it
            calls++
            calls > 1
        })

        assertFalse(retry.apply(false))
        scheduler.advanceBy(499)
        assertEquals(listOf(false), applied)
        scheduler.advanceBy(1)
        assertEquals(listOf(false, false), applied)
        assertFalse(retry.needsResume)
    }

    @Test
    fun suspendCancelsPendingResumeRetry() {
        val scheduler = ResumeRetryScheduler()
        val applied = mutableListOf<Boolean>()
        val retry = WifiWatchResumeRetry(scheduler = scheduler::schedule, applySuspended = {
            applied += it
            it
        })

        assertFalse(retry.apply(false))
        assertTrue(retry.apply(true))
        scheduler.advanceBy(30_000)
        assertEquals(listOf(false, true), applied)
        assertFalse(retry.needsResume)
    }

    @Test
    fun exhaustedRetriesWaitForAnEventInsteadOfPolling() {
        val scheduler = ResumeRetryScheduler()
        var calls = 0
        val retry = WifiWatchResumeRetry(
            delaysMillis = listOf(100L, 200L),
            scheduler = scheduler::schedule,
            applySuspended = { calls++; false },
        )

        assertFalse(retry.apply(false))
        scheduler.advanceBy(100)
        scheduler.advanceBy(200)
        assertEquals(3, calls)
        assertTrue(retry.needsResume)
        scheduler.advanceBy(60_000)
        assertEquals(3, calls)
    }

    @Test
    fun eventReconcileSucceedsAfterExhaustion() {
        val scheduler = ResumeRetryScheduler()
        var calls = 0
        val retry = WifiWatchResumeRetry(
            delaysMillis = listOf(100L),
            scheduler = scheduler::schedule,
            applySuspended = { calls++; calls > 2 },
        )

        assertFalse(retry.apply(false))
        scheduler.advanceBy(100)
        assertTrue(retry.needsResume)
        retry.reconcileIfNeeded()
        assertEquals(3, calls)
        assertFalse(retry.needsResume)
    }

    @Test
    fun thrownApplyFailureIsRetryable() {
        val scheduler = ResumeRetryScheduler()
        var calls = 0
        val retry = WifiWatchResumeRetry(scheduler = scheduler::schedule, applySuspended = {
            calls++
            if (calls == 1) error("establish failed") else true
        })

        assertFalse(retry.apply(false))
        assertTrue(retry.needsResume)
        scheduler.advanceBy(500)
        assertFalse(retry.needsResume)
    }

    @Test
    fun attemptNotificationCoversInitialAndRetry() {
        val scheduler = ResumeRetryScheduler()
        var calls = 0
        var finished = 0
        val retry = WifiWatchResumeRetry(
            delaysMillis = listOf(100L),
            scheduler = scheduler::schedule,
            applySuspended = { calls++; calls > 1 },
            onAttemptFinished = { finished++ },
        )

        retry.apply(false)
        assertEquals(1, finished)
        scheduler.advanceBy(100)
        assertEquals(2, finished)
    }
}

private class ResumeRetryScheduler {
    private var now = 0L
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
