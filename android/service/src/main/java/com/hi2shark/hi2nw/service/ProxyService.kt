package com.hi2shark.hi2nw.service

import android.app.Service
import android.content.Intent
import android.os.Binder
import android.os.IBinder
import com.hi2shark.hi2nw.common.RunId
import com.hi2shark.hi2nw.core.Core
import com.hi2shark.hi2nw.service.models.VpnOptions
import com.hi2shark.hi2nw.service.modules.ServiceModules
import com.hi2shark.hi2nw.service.modules.promoteToInitialForeground
import com.hi2shark.hi2nw.common.GlobalState
import com.hi2shark.hi2nw.service.WifiWatchState
import com.google.gson.Gson

class ProxyService : Service(), ManagedService, RunResources {
    private val modules = ServiceModules(this)
    private val runs = ManagedRuns(this)
    private val binder = LocalBinder()

    @Volatile
    override var wifiSuspendHandler: ((Boolean) -> Boolean)? = null

    override fun onDestroy() {
        try {
            runs.end()
        } finally {
            super.onDestroy()
        }
    }

    override fun onLowMemory() {
        lowCoreMemory()
        super.onLowMemory()
    }

    override fun onTrimMemory(level: Int) {
        trimCoreMemory(level)
        super.onTrimMemory(level)
    }

    inner class LocalBinder : Binder() {
        val service: ProxyService
            get() = this@ProxyService
    }

    override fun onBind(intent: Intent): IBinder = binder

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (runs.currentRun() == null) {
            runCatching { promoteToInitialForeground() }
                .onFailure { GlobalState.log("Unable to promote proxy foreground service: $it") }
        }
        if (intent?.action != ACTION_HOST_FOREGROUND_START) notifyVpnStartRequested()
        return START_STICKY
    }

    override fun start(run: RunId, options: VpnOptions, admitted: () -> Boolean) =
        runs.start(run, options, admitted)

    override fun holds(run: RunId): Boolean = runs.holds(run)

    override val isVpn = false

    override fun currentRun(): RunId? = runs.currentRun()

    override fun getWifiWatchStateJson(): String = Gson().toJson(
        modules.wifiWatchModule?.currentState(ServiceConfig.wifiSuspended.value)
            ?: WifiWatchState(suspended = ServiceConfig.wifiSuspended.value),
    )

    override fun setWifiSuspended(suspended: Boolean): Boolean = runCatching {
        if (suspended) {
            Core.stopListenerResult()
        } else {
            Core.startListener().isSuccess
        }
    }.getOrDefault(false)

    override fun stop() {
        try {
            runs.end()
        } finally {
            stopSelf()
        }
    }

    override fun startModules() = modules.start()

    override fun stopModules() = modules.stop()

    override fun openTunnel(options: VpnOptions): Tunnel? = null
}
