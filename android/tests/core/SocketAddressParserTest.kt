package com.hi2shark.hi2nw.core

import java.net.InetAddress
import org.junit.Assert.assertEquals
import org.junit.Assert.assertThrows
import org.junit.Test

class SocketAddressParserTest {
    @Test
    fun `parses IPv4 without consulting DNS`() {
        val address = SocketAddressParser.parse("192.0.2.10:443")
        assertEquals("192.0.2.10", address.address.hostAddress)
        assertEquals(443, address.port)
    }

    @Test
    fun `parses compressed and embedded IPv6 literals`() {
        assertEquals("2001:db8:0:0:0:0:0:1", SocketAddressParser.parse("[2001:db8::1]:53").address.hostAddress)
        assertEquals(
            InetAddress.getByName("::ffff:192.0.2.10").hostAddress,
            SocketAddressParser.parse("[::ffff:192.0.2.10]:80").address.hostAddress,
        )
    }

    @Test
    fun `accepts a scoped IPv6 literal`() {
        assertEquals("fe80:0:0:0:0:0:0:1", SocketAddressParser.parse("[fe80::1%2]:53").address.hostAddress)
    }

    @Test
    fun `rejects malformed and ambiguous addresses`() {
        for (raw in listOf("127.0.0.1", "192.0.2.10:65536", "[2001:db8::1]53", "2001:db8::1:53", "192.0.2.999:80")) {
            assertThrows(IllegalArgumentException::class.java) { SocketAddressParser.parse(raw) }
        }
    }
}
