package com.hi2shark.hi2nw.plugins

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class DefaultNetworkWatcherTest {
    @Test
    fun `seed reports once and identical capabilities do not re-emit`() {
        val filter = DefaultNetworkChangeFilter<String>()
        val vpnCellular = DefaultNetworkSnapshot(
            network = "vpn-1",
            wifi = false,
            cellular = true,
            vpn = true,
        )

        filter.seed(vpnCellular)
        assertEquals(mapOf("wifi" to false, "vpn" to true), filter.consumeReport())

        assertFalse(filter.onAvailable("vpn-1"))
        assertFalse(filter.onCapabilities(vpnCellular))
        assertNull(filter.consumeReport())
    }

    @Test
    fun `repeated 5G capability ticks on the same network are ignored`() {
        val filter = DefaultNetworkChangeFilter<String>()
        val cellularVpn = DefaultNetworkSnapshot(
            network = "vpn-1",
            wifi = false,
            cellular = true,
            vpn = true,
        )
        filter.seed(cellularVpn)
        filter.consumeReport()

        repeat(10) {
            assertFalse(filter.onCapabilities(cellularVpn))
            assertNull(filter.consumeReport())
        }
    }

    @Test
    fun `switching to a different network with the same transports still emits`() {
        val filter = DefaultNetworkChangeFilter<String>()
        val wifiA = DefaultNetworkSnapshot(
            network = "wifi-a",
            wifi = true,
            cellular = false,
            vpn = false,
        )
        val wifiB = DefaultNetworkSnapshot(
            network = "wifi-b",
            wifi = true,
            cellular = false,
            vpn = false,
        )

        filter.seed(wifiA)
        assertEquals(mapOf("wifi" to true, "vpn" to false), filter.consumeReport())

        assertTrue(filter.onAvailable("wifi-b"))
        assertTrue(filter.onCapabilities(wifiB))
        assertEquals(mapOf("wifi" to true, "vpn" to false), filter.consumeReport())
    }

    @Test
    fun `underlying transport change on the same VPN network still emits`() {
        val filter = DefaultNetworkChangeFilter<String>()
        val vpnWifi = DefaultNetworkSnapshot(
            network = "vpn-1",
            wifi = true,
            cellular = false,
            vpn = true,
        )
        val vpnCellular = DefaultNetworkSnapshot(
            network = "vpn-1",
            wifi = false,
            cellular = true,
            vpn = true,
        )
        val vpnEthernet = DefaultNetworkSnapshot(
            network = "vpn-1",
            wifi = false,
            cellular = false,
            vpn = true,
        )

        filter.seed(vpnWifi)
        assertEquals(mapOf("wifi" to true, "vpn" to true), filter.consumeReport())

        assertTrue(filter.onCapabilities(vpnCellular))
        assertEquals(mapOf("wifi" to false, "vpn" to true), filter.consumeReport())

        assertTrue(filter.onCapabilities(vpnEthernet))
        assertEquals(mapOf("wifi" to false, "vpn" to true), filter.consumeReport())
    }

    @Test
    fun `a transient flap back before settle suppresses the report`() {
        val filter = DefaultNetworkChangeFilter<String>()
        val wifi = DefaultNetworkSnapshot(
            network = "wifi-1",
            wifi = true,
            cellular = false,
            vpn = false,
        )
        val cellular = DefaultNetworkSnapshot(
            network = "cell-1",
            wifi = false,
            cellular = true,
            vpn = false,
        )

        filter.seed(wifi)
        filter.consumeReport()

        assertTrue(filter.onCapabilities(cellular))
        assertTrue(filter.onCapabilities(wifi))
        assertNull(filter.consumeReport())
    }

    @Test
    fun `onLost only clears the active network`() {
        val filter = DefaultNetworkChangeFilter<String>()
        val cellular = DefaultNetworkSnapshot(
            network = "cell-1",
            wifi = false,
            cellular = true,
            vpn = false,
        )
        filter.seed(cellular)
        filter.consumeReport()

        assertFalse(filter.onLost("wifi-old"))
        assertNull(filter.consumeReport())

        assertTrue(filter.onLost("cell-1"))
        assertEquals(mapOf("wifi" to false, "vpn" to false), filter.consumeReport())
    }

    @Test
    fun `reset allows a subsequent start to emit the initial state again`() {
        val filter = DefaultNetworkChangeFilter<String>()
        val cellular = DefaultNetworkSnapshot(
            network = "cell-1",
            wifi = false,
            cellular = true,
            vpn = false,
        )
        filter.seed(cellular)
        assertEquals(mapOf("wifi" to false, "vpn" to false), filter.consumeReport())

        filter.reset()
        filter.seed(cellular)
        assertEquals(mapOf("wifi" to false, "vpn" to false), filter.consumeReport())
    }
}
