package com.hi2shark.hi2nw.service

import com.hi2shark.hi2nw.common.AccessControlMode
import com.hi2shark.hi2nw.common.RunId
import com.hi2shark.hi2nw.service.models.AccessControlProps
import com.hi2shark.hi2nw.service.models.VpnOptions
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class WifiPolicyTest {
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
        systemProxy = false,
        bypassDomain = emptyList(),
        routeAddress = emptyList(),
    )

    private class Resources : RunResources {
        val events = mutableListOf<String>()
        var failAttach = false

        override fun startModules() { events += "modules up" }

        override fun stopModules() { events += "modules down" }

        override fun openTunnel(options: VpnOptions): Tunnel = object : Tunnel {
            override fun attach() {
                events += "attach"
                check(!failAttach) { "the core is not running" }
            }

            override fun discard() { events += "discard" }

            override fun detach() { events += "detach" }
        }
    }

    private class Listeners {
        var listenerStarts = 0
        var listenerStops = 0
        var listenerRunning = false
        var stopListenerResult = true

        val stopListener: () -> Boolean = {
            listenerStops++
            if (stopListenerResult) listenerRunning = false
            stopListenerResult
        }
        val startListener: () -> Boolean = {
            listenerStarts++
            listenerRunning = true
            true
        }

        fun policy(runs: ManagedRuns, options: () -> VpnOptions?) = WifiPolicy(
            runs,
            options,
            stopListener = stopListener,
            startListener = startListener,
        )
    }

    @Test
    fun `a listener stop failure does not retire the tunnel`() {
        val resources = Resources()
        val runs = ManagedRuns(resources)
        runs.start(RunId(1, 1), options) { true }
        val listeners = Listeners()
        val policy = listeners.policy(runs) { options }
        listeners.listenerRunning = true
        listeners.stopListenerResult = false

        assertFalse(policy.setSuspended(true))

        assertEquals(0, listeners.listenerStarts)
        assertEquals(listOf("modules up", "attach"), resources.events)
    }

    @Test
    fun `a tunnel detach failure restarts the listener`() {
        val events = mutableListOf<String>()
        val tunnel = object : Tunnel {
            override fun attach() { events += "attach" }
            override fun discard() { events += "discard" }
            override fun detach() {
                events += "detach"
                error("detach failed")
            }
        }
        val resources = object : RunResources {
            override fun startModules() {}
            override fun stopModules() {}
            override fun openTunnel(options: VpnOptions): Tunnel = tunnel
        }
        val runs = ManagedRuns(resources)
        runs.start(RunId(1, 1), options) { true }
        val listeners = Listeners()
        val policy = listeners.policy(runs) { options }
        listeners.listenerRunning = true

        assertFalse(policy.setSuspended(true))

        assertEquals(1, listeners.listenerStarts)
        assertEquals(listOf("attach", "detach"), events)
    }

    @Test
    fun `resume failure closes the listener and leaves no active tunnel`() {
        val resources = Resources()
        val runs = ManagedRuns(resources)
        runs.start(RunId(1, 1), options) { true }
        val listeners = Listeners()
        val policy = listeners.policy(runs) { options }
        listeners.listenerRunning = true
        assertTrue(policy.setSuspended(true))
        listeners.listenerStops = 0
        resources.failAttach = true

        assertFalse(policy.setSuspended(false))

        assertEquals(1, listeners.listenerStops)
        assertFalse(listeners.listenerRunning)
        assertTrue(runs.holds(RunId(1, 1)))
        assertEquals(listOf("modules up", "attach", "detach", "attach", "detach"), resources.events)
    }

    @Test
    fun `resume without options closes the listener`() {
        val runs = ManagedRuns(Resources())
        val listeners = Listeners()
        val policy = listeners.policy(runs) { null }

        assertFalse(policy.setSuspended(false))

        assertEquals(1, listeners.listenerStops)
        assertFalse(listeners.listenerRunning)
    }

    @Test
    fun `a false resume closes the listener`() {
        val runs = ManagedRuns(Resources())
        runs.start(RunId(1, 1), options) { true }
        runs.end()
        val listeners = Listeners()
        val policy = listeners.policy(runs) { options }

        assertFalse(policy.setSuspended(false))

        assertEquals(1, listeners.listenerStops)
        assertFalse(listeners.listenerRunning)
    }
}
