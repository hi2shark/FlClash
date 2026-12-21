package com.hi2shark.hi2nw.service

import java.net.InetAddress
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class SystemDnsFormatterTest {
    @Test
    fun `orders IPv4 before IPv6 and ignores input reordering`() {
        val first = formatSystemDnsServers(
            listOf(
                InetAddress.getByName("240e::1"),
                InetAddress.getByName("223.5.5.5"),
                InetAddress.getByName("119.29.29.29"),
                InetAddress.getByName("2400:3200::1"),
            ),
        )
        val reordered = formatSystemDnsServers(
            listOf(
                InetAddress.getByName("2400:3200::1"),
                InetAddress.getByName("119.29.29.29"),
                InetAddress.getByName("223.5.5.5"),
                InetAddress.getByName("240e::1"),
            ),
        )

        assertEquals(
            listOf(
                "119.29.29.29:53",
                "223.5.5.5:53",
                "[${InetAddress.getByName("2400:3200::1").hostAddress}]:53",
                "[${InetAddress.getByName("240e::1").hostAddress}]:53",
            ),
            first,
        )
        assertEquals(first, reordered)
    }

    @Test
    fun `drops unspecified loopback multicast duplicate and link-local when routable exist`() {
        val formatted = formatSystemDnsServers(
            listOf(
                InetAddress.getByName("0.0.0.0"),
                InetAddress.getByName("::"),
                InetAddress.getByName("127.0.0.1"),
                InetAddress.getByName("::1"),
                InetAddress.getByName("224.0.0.251"),
                InetAddress.getByName("ff02::fb"),
                InetAddress.getByName("fe80::1"),
                InetAddress.getByName("169.254.1.1"),
                InetAddress.getByName("192.168.1.1"),
                InetAddress.getByName("192.168.1.1"),
            ),
        )

        assertEquals(listOf("192.168.1.1:53"), formatted)
    }

    @Test
    fun `keeps link-local servers when no other usable address exists`() {
        val formatted = formatSystemDnsServers(
            listOf(
                InetAddress.getByName("127.0.0.1"),
                InetAddress.getByName("fe80::1"),
            ),
        )

        assertEquals(listOf("[${InetAddress.getByName("fe80::1").hostAddress}]:53"), formatted)
    }

    @Test
    fun `suppresses empty publish only while waiting for initial link properties`() {
        val current = listOf("192.168.1.1:53")

        assertFalse(shouldPublishSystemDns(current, emptyList(), awaitingLinkProperties = true))
        assertTrue(shouldPublishSystemDns(current, emptyList(), awaitingLinkProperties = false))
        assertFalse(shouldPublishSystemDns(current, current, awaitingLinkProperties = false))
        assertTrue(
            shouldPublishSystemDns(
                current,
                listOf("223.5.5.5:53"),
                awaitingLinkProperties = true,
            ),
        )
    }
}
