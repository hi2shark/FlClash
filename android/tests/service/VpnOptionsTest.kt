package com.hi2shark.hi2nw.service.models

import com.hi2shark.hi2nw.common.AccessControlMode
import com.google.gson.Gson
import com.google.gson.JsonParser
import java.io.File
import java.net.Inet4Address
import java.net.Inet6Address
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertThrows
import org.junit.Assert.assertTrue
import org.junit.Test

private fun optionsWithRoutes(routeAddress: List<String>) = VpnOptions(
    enable = true,
    port = 7890,
    ipv6 = true,
    dnsEnable = true,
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
    routeAddress = routeAddress,
)

class ToCIDRTest {
    @Test
    fun `parses an IPv4 network`() {
        val cidr = "192.168.1.0/24".toCIDR()

        assertTrue(cidr.address is Inet4Address)
        assertEquals("192.168.1.0", cidr.address.hostAddress)
        assertEquals(24, cidr.prefixLength)
    }

    @Test
    fun `parses an IPv6 network`() {
        val cidr = "fd00::/8".toCIDR()

        assertTrue(cidr.address is Inet6Address)
        assertEquals(8, cidr.prefixLength)
    }

    @Test
    fun `accepts the boundary prefix lengths`() {
        assertEquals(0, "0.0.0.0/0".toCIDR().prefixLength)
        assertEquals(32, "10.0.0.1/32".toCIDR().prefixLength)
        assertEquals(0, "::/0".toCIDR().prefixLength)
        assertEquals(128, "fd00::1/128".toCIDR().prefixLength)
    }

    @Test
    fun `rejects an address without a prefix`() {
        val error = assertThrows(IllegalArgumentException::class.java) {
            "192.168.1.0".toCIDR()
        }
        assertTrue(error.message!!.contains("Invalid CIDR format"))
    }

    @Test
    fun `rejects an address with too many segments`() {
        assertThrows(IllegalArgumentException::class.java) {
            "192.168.1.0/24/8".toCIDR()
        }
    }

    @Test
    fun `rejects a non-numeric prefix`() {
        val error = assertThrows(IllegalArgumentException::class.java) {
            "192.168.1.0/abc".toCIDR()
        }
        assertTrue(error.message!!.contains("Invalid prefix length"))
    }

    @Test
    fun `rejects an IPv4 prefix above 32`() {
        assertThrows(IllegalArgumentException::class.java) {
            "192.168.1.0/33".toCIDR()
        }
    }

    @Test
    fun `rejects an IPv6 prefix above 128`() {
        assertThrows(IllegalArgumentException::class.java) {
            "fd00::/129".toCIDR()
        }
    }

    @Test
    fun `rejects a negative prefix`() {
        assertThrows(IllegalArgumentException::class.java) {
            "192.168.1.0/-1".toCIDR()
        }
    }
}

class RouteAddressTest {
    private fun VpnOptions.installed() = buildList<CIDR> {
        addRoutes { address, prefix -> add(CIDR(address, prefix)) }
    }

    @Test
    fun `installs exactly the routes Flutter syncs`() {
        val sent = JsonParser.parseString(File("../../test/fixtures/vpn_routes.json").readText()).asJsonObject
        fun routes(name: String) = Gson().fromJson(sent[name], VpnOptions::class.java).installed()

        val v4 = "0.0.0.0/0".toCIDR()
        val v6 = "::/0".toCIDR()
        assertEquals(listOf(v4, v6), routes("all"))
        assertEquals(listOf(v4), routes("ipv4"))
        assertEquals(listOf(v6), routes("ipv6"))
        assertEquals(emptyList<CIDR>(), routes("excluded"))
        assertEquals(emptyList<CIDR>(), routes("private"))
    }

    @Test
    fun `preserves order within each enabled family`() {
        val options = optionsWithRoutes(listOf("192.168.1.0/24", "fd00::/8", "10.0.0.0/8", "2000::/3"))
        val expected = listOf("192.168.1.0/24", "10.0.0.0/8", "fd00::/8", "2000::/3").map(String::toCIDR)
        assertEquals(expected, options.installed())
        assertEquals(expected.take(2), options.copy(ipv6 = false).installed())
    }

    @Test
    fun `a malformed entry falls back for every enabled family`() {
        val options = optionsWithRoutes(listOf("192.168.1.0/24", "not-a-cidr"))
        assertEquals(listOf("0.0.0.0/0".toCIDR(), "::/0".toCIDR()), options.installed())
        assertEquals(listOf("0.0.0.0/0".toCIDR()), options.copy(ipv6 = false).installed())
    }

    @Test
    fun `a rejected prefix falls back only for its own family`() {
        val options = optionsWithRoutes(listOf("10.0.0.0/8", "2000::/3"))
        val added = mutableListOf<CIDR>()
        options.addRoutes { address, prefix ->
            require(prefix != 8)
            added.add(CIDR(address, prefix))
        }
        assertEquals(listOf("0.0.0.0/0".toCIDR(), "2000::/3".toCIDR()), added)
    }
}

class TunOptionsTest {
    @Test
    fun `an unset mtu falls back to the core default`() {
        assertEquals(9000, optionsWithRoutes(emptyList()).tunMtu)
        assertEquals(1400, optionsWithRoutes(emptyList()).copy(mtu = 1400).tunMtu)
    }
}

class TunAddressesTest {
    private val routes = mutableListOf<String>()
    private val addresses = mutableListOf<String>()
    private val dns = mutableListOf<String>()
    private var failure: Exception? = null

    private fun VpnOptions.install(reject6: Boolean = false) = configureTun(
        addAddress = { ip, prefix ->
            if (reject6 && ip is Inet6Address) error("unsupported")
            addresses.add("${ip.hostAddress}/$prefix")
        },
        addRoute = { ip, prefix -> routes.add("${ip.hostAddress}/$prefix") },
        addDns = { dns.add(it) },
        onIpv6Failure = { failure = it },
    )

    @Test
    fun oldSnapshot() {
        val gson = Gson()
        val old = gson.fromJson(gson.toJson(optionsWithRoutes(emptyList())), VpnOptions::class.java)
        val tun = old.install()
        assertEquals(listOf("198.18.0.1/30", "fdfe:dcba:9876::1/126"), tun.address)
        assertEquals(listOf("198.18.0.2", "fdfe:dcba:9876::2"), dns)
        assertEquals(dns, tun.dns)
        assertTrue(routes.isEmpty())
    }

    @Test
    fun explicitDualStack() {
        val tun = optionsWithRoutes(listOf("10.1.0.0/16", "fd11::/16")).copy(
            inet4Address = "10.1.0.255/23",
            inet6Address = "fd12::ffff/96",
        ).install()
        assertEquals(listOf("10.1.0.255/23", "fd12::ffff/96"), tun.address)
        assertEquals(listOf("10.1.0.255/23", "fd12:0:0:0:0:0:0:ffff/96"), addresses)
        assertEquals(listOf("10.1.1.0", "fd12:0:0:0:0:0:1:0"), dns)
        assertEquals(dns, tun.dns)
        assertEquals(listOf("10.1.0.0/16", "fd11:0:0:0:0:0:0:0/16", "fd12:0:0:0:0:0:1:0/128"), routes)
    }

    @Test
    fun hijackWithoutIpv6() {
        val tun = optionsWithRoutes(listOf("10.1.2.0/31")).copy(
            ipv6 = false, dnsHijacking = true, inet4Address = "10.1.2.1/24", inet6Address = "fd12::1/64",
        ).install()
        assertEquals(listOf("10.1.2.0/31", "10.1.2.2/32"), routes)
        assertEquals(listOf("10.1.2.2"), dns)
        assertEquals(listOf("0.0.0.0"), tun.dns)
        assertEquals(listOf("10.1.2.1/24"), tun.address)
    }

    @Test
    fun rejectedIpv6() {
        val tun = optionsWithRoutes(listOf("0.0.0.0/0", "::/0")).copy(
            inet4Address = "10.1.2.1/30", inet6Address = "fd12::1/64",
        ).install(reject6 = true)
        assertEquals("unsupported", failure?.message)
        assertEquals(listOf("0.0.0.0/0"), routes)
        assertEquals(listOf("10.1.2.2"), dns)
        assertEquals(dns, tun.dns)
        assertEquals(listOf("10.1.2.1/30"), tun.address)
    }

    @Test
    fun invalidEndpoint() {
        for (value in listOf("localhost/30", "10.0.0.1/33", "10.0.0.2/30", "10.0.0.0/24", "::1/126")) {
            assertThrows(IllegalArgumentException::class.java) {
                optionsWithRoutes(emptyList()).copy(inet4Address = value).install()
            }
        }
    }

    @Test
    fun `DNS advertising off keeps endpoint routes without publishing endpoint DNS`() {
        val options = optionsWithRoutes(listOf("192.168.0.0/16")).copy(
            ipv6 = false,
            dnsEnable = false,
            routeExcludeAddress = listOf("10.0.0.0/8"),
            inet4Address = "10.1.2.1/24",
        )
        val tun = options.install()

        assertEquals(listOf("10.1.2.1/24"), tun.address)
        assertTrue(dns.isEmpty())
        assertEquals(emptyList<String>(), tun.dns)
        assertEquals(listOf("192.168.0.0/16", "10.1.2.2/32"), routes)
        assertEquals(listOf("10.0.0.0/8".toCIDR()), options.routeExclusions())
    }
}

class RouteExclusionTest {
    @Test
    fun `native exclusions keep valid routes from both families and ignore malformed entries`() {
        val options = optionsWithRoutes(listOf("0.0.0.0/0", "::/0")).copy(
            routeExcludeAddress = listOf("10.0.0.0/8", "fd00::/8", "invalid", "192.0.2.1/33"),
        )
        assertEquals(
            listOf("10.0.0.0/8".toCIDR(), "fd00::/8".toCIDR()),
            options.routeExclusions(),
        )
    }
}

class VpnDnsOptionsTest {
    @Test
    fun `legacy options default DNS advertising off and an explicit switch round-trips`() {
        val gson = Gson()
        val legacy = gson.fromJson(
            """{"enable":true,"port":7890,"ipv6":false,"dnsHijacking":false,"accessControlProps":{"enable":false,"mode":"rejectSelected","acceptList":[],"rejectList":[]},"allowBypass":false,"systemProxy":false,"bypassDomain":[],"routes":[]}""",
            VpnOptions::class.java,
        )
        assertEquals(false, legacy.dnsEnable)
        val enabled = legacy.copy(routeExcludeAddress = emptyList(), dnsEnable = true)
        assertEquals(true, gson.fromJson(gson.toJson(enabled), VpnOptions::class.java).dnsEnable)
    }

    @Test
    fun `omitted optional arguments keep their declared defaults`() {
        val defaults = VpnOptions(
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

        assertEquals(false, defaults.dnsEnable)
        assertEquals(emptyList<String>(), defaults.routeExcludeAddress)
        assertNull(defaults.inet4Address)
        assertNull(defaults.inet6Address)
        assertEquals(0, defaults.mtu)
        assertNull(defaults.congestionController)
    }
}

class VpnOptionsSerializationTest {
    @Test
    fun `every field round-trips through JSON`() {
        val options = optionsWithRoutes(listOf("0.0.0.0/0", "::/0")).copy(
            dnsEnable = false,
            dnsHijacking = true,
            accessControlProps = AccessControlProps(
                enable = true,
                mode = AccessControlMode.REJECT_SELECTED,
                acceptList = listOf("a.test"),
                rejectList = listOf("b.test"),
            ),
            allowBypass = true,
            systemProxy = false,
            bypassDomain = listOf("example.test"),
            routeExcludeAddress = listOf("10.0.0.0/8", "fd00::/8"),
            mtu = 1400,
            congestionController = "bbr",
            inet4Address = "10.1.2.1/24",
            inet6Address = "fd12::1/64",
        )

        val restored = Gson().fromJson(Gson().toJson(options), VpnOptions::class.java)

        assertEquals(options, restored)
    }

    @Test
    fun `explicit DNS off and route exclusions survive serialization`() {
        val options = optionsWithRoutes(listOf("0.0.0.0/0", "::/0")).copy(
            dnsEnable = false,
            routeExcludeAddress = listOf("192.168.0.0/16", "2000::/3"),
        )

        val restored = Gson().fromJson(Gson().toJson(options), VpnOptions::class.java)

        assertEquals(false, restored.dnsEnable)
        assertEquals(listOf("192.168.0.0/16", "2000::/3"), restored.routeExcludeAddress)
        assertEquals(
            listOf("192.168.0.0/16".toCIDR(), "2000::/3".toCIDR()),
            restored.routeExclusions(),
        )
    }
}
