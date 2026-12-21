package com.hi2shark.hi2nw.service

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class WifiWatchRssiHysteresisTest {
    @Test
    fun entersTrustedAtEnterThreshold() {
        assertTrue(WifiWatchRssi.isTrusted(WifiWatchRssi.RSSI_ENTER_TRUSTED_DBM, false))
        assertTrue(WifiWatchRssi.isTrusted(-70, false))
    }

    @Test
    fun exitsTrustedBelowExitThreshold() {
        assertFalse(WifiWatchRssi.isTrusted(WifiWatchRssi.RSSI_EXIT_TRUSTED_DBM - 1, true))
        assertFalse(WifiWatchRssi.isTrusted(-90, true))
    }

    @Test
    fun midBandKeepsPreviousDecision() {
        val mid = (WifiWatchRssi.RSSI_ENTER_TRUSTED_DBM + WifiWatchRssi.RSSI_EXIT_TRUSTED_DBM) / 2
        assertTrue(WifiWatchRssi.isTrusted(mid, true))
        assertFalse(WifiWatchRssi.isTrusted(mid, false))
    }

    @Test
    fun unknownRssiIsNeverTrusted() {
        assertFalse(WifiWatchRssi.isTrusted(null, true))
        assertFalse(WifiWatchRssi.isTrusted(null, false))
    }
}
