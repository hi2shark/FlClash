package com.hi2shark.hi2nw.service.modules

import android.app.Service
import com.hi2shark.hi2nw.service.ManagedService
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.CoroutineExceptionHandler
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel

internal interface ServiceModule {
    fun start()

    fun stop()
}

internal class ServiceModules(private val service: Service) {
    private var scope: CoroutineScope? = null
    private var modules = emptyList<ServiceModule>()

    var wifiWatchModule: WifiWatchModule? = null
        private set

    @Synchronized
    fun start() {
        if (scope != null) return

        val nextScope = CoroutineScope(
            SupervisorJob() + Dispatchers.Default + CoroutineExceptionHandler { _, error ->
                com.hi2shark.hi2nw.common.GlobalState.log("Service module coroutine failed: $error")
            },
        )
        val managed = service as? ManagedService
        val wifiWatch = WifiWatchModule(
            service,
            onSuspendRequest = { suspended -> managed?.wifiSuspendHandler?.invoke(suspended) == true },
            onStateChanged = { managed?.publishWifiWatchState() },
        )
        this.wifiWatchModule = wifiWatch
        val nextModules = listOf(
            NotificationModule(service, nextScope),
            MemoryPressureModule(service, nextScope),
            wifiWatch,
        )
        val startedModules = mutableListOf<ServiceModule>()

        try {
            nextModules.forEach { module ->
                module.start()
                startedModules.add(module)
            }
            scope = nextScope
            modules = nextModules
        } catch (error: Throwable) {
            nextScope.cancel()
            wifiWatchModule = null
            startedModules.asReversed().forEach { module ->
                runCatching { module.stop() }
            }
            throw error
        }
    }

    @Synchronized
    fun stop() {
        val currentScope = scope ?: return
        val currentModules = modules
        scope = null
        modules = emptyList()
        wifiWatchModule = null

        currentScope.cancel()
        currentModules.asReversed().forEach { module ->
            runCatching { module.stop() }
        }
    }
}
