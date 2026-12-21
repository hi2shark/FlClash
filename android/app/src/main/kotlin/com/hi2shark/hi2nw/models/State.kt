package com.hi2shark.hi2nw.models

import com.hi2shark.hi2nw.service.models.VpnOptions
import com.google.gson.JsonObject

data class SharedState(
    val startTip: String = "Starting VPN...",
    val stopTip: String = "Stopping VPN...",
    val currentProfileName: String = "HI2NW",
    val stopText: String = "Stop",
    val suspendedText: String = "Suspended…",
    val suspendOnWifiSsids: List<String> = emptyList(),
    val allowLan: Boolean = false,
    val bypassPrivateRoute: Boolean = true,
    val onlyStatisticsProxy: Boolean = false,
    val showStopAction: Boolean = true,
    val mitm: Boolean = false,
    val vpnOptions: VpnOptions? = null,
    val externalController: String = "",
    val externalControllerCors: Boolean = false,
)

data class StoredState(val shared: SharedState = SharedState(), val legacySetup: JsonObject? = null)

data class RunObservation(val options: VpnOptions, val startedAt: Long)
