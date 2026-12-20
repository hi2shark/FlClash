package com.hi2shark.hi2nw.service

import org.junit.Assert.assertEquals
import org.junit.Test

class WifiNetworkSelectionTest {
    @Test
    fun preferredDefaultWifiWinsOverStaleTrustedWifi() {
        val selection = selectWifiNetwork(
            candidates = listOf(
                WifiNetworkCandidate("old-home", "Home", true),
                WifiNetworkCandidate("new-cafe", "Cafe", false),
            ),
            preferredKey = "new-cafe",
            fallbackSsid = "Home",
        )
        assertEquals(WifiNetworkSelection("new-cafe", WifiNetworkSelectionSource.PREFERRED), selection)
    }

    @Test
    fun unmatchedDeviceSsidUsesFailOpenFallback() {
        val selection = selectWifiNetwork(
            candidates = listOf(WifiNetworkCandidate("old-home", "Home", true)),
            preferredKey = null,
            fallbackSsid = "Cafe",
        )
        assertEquals(WifiNetworkSelection<String>(null, WifiNetworkSelectionSource.FALLBACK_ONLY), selection)
    }

    @Test
    fun preferredWifiMissingFromCallbackCacheStaysUnresolved() {
        val selection = selectWifiNetwork(
            candidates = listOf(WifiNetworkCandidate("old-home", "Home", true)),
            preferredKey = "new-cafe",
            fallbackSsid = "Home",
        )
        assertEquals(
            WifiNetworkSelection("new-cafe", WifiNetworkSelectionSource.PREFERRED_PENDING),
            selection,
        )
    }

    @Test
    fun preferredWifiWithUnresolvedSsidStaysPending() {
        val selection = selectWifiNetwork(
            candidates = listOf(
                WifiNetworkCandidate("new-cafe", null, false),
                WifiNetworkCandidate("old-home", "Home", true),
            ),
            preferredKey = "new-cafe",
            fallbackSsid = "Home",
        )
        assertEquals(
            WifiNetworkSelection("new-cafe", WifiNetworkSelectionSource.PREFERRED_PENDING),
            selection,
        )
    }

    @Test
    fun matchingDeviceSsidSelectsCallbackNetwork() {
        val selection = selectWifiNetwork(
            candidates = listOf(
                WifiNetworkCandidate("old-home", "Home", false),
                WifiNetworkCandidate("current", "Cafe", false),
            ),
            preferredKey = null,
            fallbackSsid = "Cafe",
        )
        assertEquals(WifiNetworkSelection("current", WifiNetworkSelectionSource.FALLBACK_MATCH), selection)
    }

    @Test
    fun trustedNetworkWinsWithoutDeviceOrDefaultAnchor() {
        val selection = selectWifiNetwork(
            candidates = listOf(
                WifiNetworkCandidate("untrusted", "Cafe", false),
                WifiNetworkCandidate("trusted", "Home", true),
            ),
            preferredKey = null,
            fallbackSsid = null,
        )
        assertEquals(WifiNetworkSelection("trusted", WifiNetworkSelectionSource.TRUSTED), selection)
    }

    @Test
    fun emptyCandidatesHaveNoSelection() {
        val selection = selectWifiNetwork<String>(emptyList(), null, null)
        assertEquals(WifiNetworkSelection(null, WifiNetworkSelectionSource.NONE), selection)
    }
}
