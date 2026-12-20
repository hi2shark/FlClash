package com.hi2shark.hi2nw.service

import android.app.Service
import android.content.ComponentCallbacks2
import com.hi2shark.hi2nw.common.BroadcastAction
import com.hi2shark.hi2nw.common.GlobalState
import com.hi2shark.hi2nw.common.RunId
import com.hi2shark.hi2nw.common.putRunId
import com.hi2shark.hi2nw.common.sendBroadcast
import com.hi2shark.hi2nw.core.Core
import com.hi2shark.hi2nw.service.models.VpnOptions
import java.util.concurrent.Executor
import java.util.concurrent.Executors

interface ManagedService {
    fun start(run: RunId, options: VpnOptions, admitted: () -> Boolean)

    fun holds(run: RunId): Boolean

    fun stop()

    val isVpn: Boolean get() = false

    fun currentRun(): RunId? = null

    fun setWifiSuspended(suspended: Boolean): Boolean = true

    fun getWifiWatchStateJson(): String = "{}"

    var wifiSuspendHandler: ((Boolean) -> Boolean)?
        get() = null
        set(value) {}

    fun publishWifiWatchState() {
        ServiceConfig.updateWifiWatchState(getWifiWatchStateJson())
    }
}

const val ACTION_HOST_FOREGROUND_START =
    "com.hi2shark.hi2nw.service.action.HOST_FOREGROUND_START"

internal fun Service.notifyVpnStartRequested() {
    GlobalState.log("VPN start requested")
    BroadcastAction.VPN_START_REQUESTED.sendBroadcast()
}

internal fun Service.notifyVpnRevoked(run: RunId) {
    GlobalState.log("VPN permission revoked")
    BroadcastAction.VPN_REVOKED.sendBroadcast { putRunId(run) }
}

// Memory callbacks run on the main thread, and a Core call can wait there for a
// session to open.
private val coreMemoryCalls =
    Executors.newSingleThreadExecutor { task -> Thread(task, "core-memory").apply { isDaemon = true } }

@Suppress("DEPRECATION")
internal fun trimCoreMemory(
    level: Int,
    calls: Executor = coreMemoryCalls,
) = calls.execute {
    MitmPressure.onTrimMemory(level)
    if (level == ComponentCallbacks2.TRIM_MEMORY_RUNNING_LOW ||
        level == ComponentCallbacks2.TRIM_MEMORY_RUNNING_CRITICAL
    ) {
        Core.forceGC()
    }
}

internal fun lowCoreMemory(calls: Executor = coreMemoryCalls) =
    calls.execute {
        MitmPressure.onLowMemory()
        Core.forceGC()
    }
