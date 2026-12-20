package com.hi2shark.hi2nw.service

internal object WifiWatchRssi {
    const val RSSI_ENTER_TRUSTED_DBM = -75
    const val RSSI_EXIT_TRUSTED_DBM = -85

    fun isTrusted(rssi: Int?, wasTrusted: Boolean): Boolean = when {
        rssi == null -> false
        rssi >= RSSI_ENTER_TRUSTED_DBM -> true
        rssi < RSSI_EXIT_TRUSTED_DBM -> false
        else -> wasTrusted
    }
}
