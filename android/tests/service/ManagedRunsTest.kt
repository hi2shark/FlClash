package com.hi2shark.hi2nw.service

import com.hi2shark.hi2nw.common.AccessControlMode
import com.hi2shark.hi2nw.common.RunId
import com.hi2shark.hi2nw.service.models.AccessControlProps
import com.hi2shark.hi2nw.service.models.VpnOptions
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

private val options = VpnOptions(
    enable = true,
    port = 7890,
    ipv6 = false,
    dnsHijacking = false,
    accessControlProps = AccessControlProps(
        enable = false,
        mode = AccessControlMode.ACCEPT_SELECTED,
        acceptList = emptyList(),
        rejectList = emptyList(),
    ),
    allowBypass = false,
    systemProxy = true,
    bypassDomain = emptyList(),
    routeAddress = emptyList(),
)

private class Resources : RunResources {
    val events = mutableListOf<String>()
    var failAttach = false
    var duringOpen: () -> Unit = {}
    var openTunnel: Tunnel? = null

    override fun startModules() {
        events += "modules up"
    }

    override fun stopModules() {
        events += "modules down"
    }

    override fun openTunnel(options: VpnOptions): Tunnel {
        duringOpen()
        openTunnel?.let { return it }
        return object : Tunnel {
            override fun attach() {
                events += "attach"
                check(!failAttach) { "the core is not running" }
            }

            override fun discard() {
                events += "discard"
            }

            override fun detach() {
                events += "detach"
            }
        }
    }
}

class ManagedRunsTest {
    private val resources = Resources()
    private val runs = ManagedRuns(resources)

    private fun start(serial: Long, admitted: () -> Boolean = { true }) =
        runs.start(RunId(1, serial), options, admitted)

    @Test
    fun `a Core that fails to take the tunnel still has it detached`() {
        resources.failAttach = true

        val error = runCatching { start(1) }.exceptionOrNull()

        assertTrue(error is IllegalStateException)
        assertEquals(listOf("modules up", "attach", "modules down", "detach"), resources.events)
        assertNull(runs.end())
    }

    @Test
    fun `an end releases that run once and names it`() {
        start(1)

        assertTrue(runs.holds(RunId(1, 1)))
        assertEquals(RunId(1, 1), runs.end())
        assertFalse(runs.holds(RunId(1, 1)))
        assertNull(runs.end())
        assertEquals(listOf("modules up", "attach", "modules down", "detach"), resources.events)
    }

    @Test
    fun `a new run releases what the previous one still held before taking its own`() {
        start(1)
        start(2)

        assertEquals(
            listOf("modules up", "attach", "modules down", "detach", "modules up", "attach"),
            resources.events,
        )
        assertFalse(runs.holds(RunId(1, 1)))
        assertEquals(RunId(1, 2), runs.end())
    }

    @Test
    fun `a run no longer wanted discards its tunnel and never attaches it`() {
        val error = runCatching { start(1) { false } }.exceptionOrNull()

        assertTrue(error is IllegalStateException)
        assertEquals(listOf("modules up", "discard", "modules down"), resources.events)
    }

    @Test
    fun `a run ended while its tunnel opens discards it whatever the caller wants`() {
        resources.duringOpen = { runs.end() }

        val error = runCatching { start(1) }.exceptionOrNull()

        assertTrue(error is IllegalStateException)
        assertEquals(listOf("modules up", "modules down", "discard"), resources.events)
    }

    @Test
    fun `suspend keeps the run and modules while resume opens a fresh tunnel`() {
        start(1)

        assertTrue(runs.suspend())
        assertTrue(runs.suspend())
        assertTrue(runs.holds(RunId(1, 1)))
        assertEquals(listOf("modules up", "attach", "detach"), resources.events)

        assertTrue(runs.resume(options) { true })
        assertEquals(
            listOf("modules up", "attach", "detach", "attach"),
            resources.events,
        )
    }

    @Test
    fun `a failed resume leaves the suspended run available for retry`() {
        start(1)
        runs.suspend()
        resources.failAttach = true

        val error = runCatching { runs.resume(options) { true } }.exceptionOrNull()

        assertTrue(error is IllegalStateException)
        assertTrue(runs.holds(RunId(1, 1)))
        assertEquals(listOf("modules up", "attach", "detach", "attach", "detach"), resources.events)
    }

    @Test
    fun `a failed attach is released once and leaves no run to end`() {
        resources.failAttach = true

        val error = runCatching { start(1) }.exceptionOrNull()

        assertTrue(error is IllegalStateException)
        assertEquals(listOf("modules up", "attach", "modules down", "detach"), resources.events)
        assertNull(runs.end())
        assertEquals(listOf("modules up", "attach", "modules down", "detach"), resources.events)
    }

    @Test
    fun `a failed attach detaches instead of discarding the descriptor`() {
        resources.failAttach = true

        val error = runCatching { start(1) }.exceptionOrNull()

        assertTrue(error is IllegalStateException)
        assertEquals(listOf("modules up", "attach", "modules down", "detach"), resources.events)
        assertTrue(runs.suspend().not())
    }

    @Test
    fun `a failed resume leaves no active tunnel for a later retry`() {
        start(1)
        runs.suspend()
        resources.failAttach = true

        val error = runCatching { runs.resume(options) { true } }.exceptionOrNull()

        assertTrue(error is IllegalStateException)
        resources.failAttach = false
        assertTrue(runs.resume(options) { true })
        assertEquals(
            listOf("modules up", "attach", "detach", "attach", "detach", "attach"),
            resources.events,
        )
    }

    @Test
    fun `a run ended before resume cannot open another tunnel`() {
        start(1)
        runs.suspend()
        runs.end()

        assertFalse(runs.resume(options) { true })
        assertEquals(listOf("modules up", "attach", "detach", "modules down"), resources.events)
    }
}
