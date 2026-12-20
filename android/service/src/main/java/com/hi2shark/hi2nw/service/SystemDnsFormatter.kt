package com.hi2shark.hi2nw.service

import java.net.Inet4Address
import java.net.Inet6Address
import java.net.InetAddress

internal fun formatSystemDnsServers(
    addresses: Iterable<InetAddress>,
    port: Int = 53,
): List<String> {
    val usable = addresses.filter { address ->
        (address is Inet4Address || address is Inet6Address) &&
            !address.isAnyLocalAddress &&
            !address.isLoopbackAddress &&
            !address.isMulticastAddress
    }
    val preferred = usable.filterNot { it.isLinkLocalAddress }.ifEmpty { usable }
    val ipv4 = preferred
        .filterIsInstance<Inet4Address>()
        .map { "${it.hostAddress}:$port" }
        .distinct()
        .sorted()
    val ipv6 = preferred
        .filterIsInstance<Inet6Address>()
        .map { "[${it.hostAddress}]:$port" }
        .distinct()
        .sorted()
    return ipv4 + ipv6
}

internal fun shouldPublishSystemDns(
    current: List<String>,
    next: List<String>,
    awaitingLinkProperties: Boolean,
): Boolean {
    if (awaitingLinkProperties && next.isEmpty()) {
        return false
    }
    return next != current
}
