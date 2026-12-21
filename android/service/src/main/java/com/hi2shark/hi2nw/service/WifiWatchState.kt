package com.hi2shark.hi2nw.service

data class WifiWatchState(
    val ssid: String? = null,
    val rssi: Int? = null,
    val validated: Boolean = false,
    val wifiPresent: Boolean = false,
    val suspended: Boolean = false,
    val pendingSuspendDeadline: Long? = null,
)
