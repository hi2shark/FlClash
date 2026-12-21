package com.hi2shark.hi2nw

import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.ServiceConnection
import androidx.core.content.ContextCompat
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import com.hi2shark.hi2nw.common.GlobalState
import com.hi2shark.hi2nw.common.RunId
import com.hi2shark.hi2nw.common.intent
import com.hi2shark.hi2nw.core.Core
import com.hi2shark.hi2nw.service.ManagedService
import com.hi2shark.hi2nw.service.NetworkObserver
import com.hi2shark.hi2nw.service.ProxyService
import com.hi2shark.hi2nw.service.ACTION_HOST_FOREGROUND_START
import com.hi2shark.hi2nw.service.VpnService
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.filterNotNull
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlinx.coroutines.withContext
import kotlinx.coroutines.withTimeout
import kotlin.coroutines.resume
import kotlin.coroutines.resumeWithException

object ServiceController {
    internal val runner = ServiceRunner(
        system = createAndroidServiceSystem(),
        log = GlobalState::log,
        onLost = ServiceState.machine::handleBindingLost,
    )

    suspend fun quickSetup(
        initParams: String,
        replay: String,
    ): Result<Unit> = runCatching {
        NetworkObserver.start()
        suspendCancellableCoroutine { continuation ->
            Core.quickSetup(initParams, replay, SystemCaStore::trusts) { error ->
                if (error == null) continuation.resume(Unit) else continuation.resumeWithException(error)
            }
        }
    }

    fun setWifiSuspended(run: RunId?, suspended: Boolean): Boolean =
        ServiceState.machine.setWifiSuspended(run, suspended)

    fun getWifiWatchState(): String =
        runner.connectedService()?.getWifiWatchStateJson() ?: "{}"
}

private fun createAndroidServiceSystem(): ServiceSystem = object : ServiceSystem {
    override suspend fun bind(mode: ServiceMode, onLost: (String) -> Unit): ServiceBinding {
        val intent = when (mode) {
            ServiceMode.VPN -> VpnService::class.intent
            ServiceMode.PROXY -> ProxyService::class.intent
        }
        return ManagedServiceBinding(intent, onLost).also { it.bind() }
    }

    override fun stopServices() {
        listOf(VpnService::class.intent, ProxyService::class.intent).forEach { intent ->
            runCatching { GlobalState.application.stopService(intent) }
                .onFailure { error ->
                    GlobalState.log("Unable to stop ${intent.component?.className}: $error")
                }
        }
    }

    override fun startListener(): Result<Unit> = Core.startListener()

    override fun stopListener() = Core.stopListener()
}

private class ManagedServiceBinding(
    private val intent: Intent,
    private val onDisconnected: (String) -> Unit,
) : ServiceConnection, ServiceBinding {
    private val serviceState = MutableStateFlow<Result<ManagedService>?>(null)
    private var isBound = false

    suspend fun bind() {
        withContext(Dispatchers.Main.immediate) {
            serviceState.value = null
            val foregroundIntent = Intent(intent).setAction(ACTION_HOST_FOREGROUND_START)
            val foregroundStarted = runCatching {
                ContextCompat.startForegroundService(GlobalState.application, foregroundIntent)
            }.onFailure { error ->
                GlobalState.log("Unable to start foreground service: $error")
            }.isSuccess
            try {
                isBound = GlobalState.application.bindService(
                    intent,
                    this@ManagedServiceBinding,
                    Context.BIND_AUTO_CREATE,
                )
                check(isBound) { "bindService() failed" }
            } catch (error: Exception) {
                if (foregroundStarted) {
                    runCatching { GlobalState.application.stopService(foregroundIntent) }
                        .onFailure { stopError ->
                            GlobalState.log("Unable to stop unbound foreground service: $stopError")
                        }
                }
                throw error
            }
        }
    }

    override suspend fun service(): ManagedService = withTimeout(CONNECTION_TIMEOUT_MILLIS) {
        serviceState.filterNotNull().first().getOrThrow()
    }

    override fun connectedService(): ManagedService? = serviceState.value?.getOrNull()

    override fun unbind() {
        serviceState.value = null
        if (!isBound) return
        isBound = false
        mainHandler.post {
            runCatching { GlobalState.application.unbindService(this) }
                .onFailure { GlobalState.log("Unable to unbind background service: $it") }
        }
    }

    override fun onServiceConnected(name: ComponentName?, binder: IBinder?) {
        runCatching {
            when (binder) {
                is VpnService.LocalBinder -> binder.service
                is ProxyService.LocalBinder -> binder.service
                null -> error("Binder is empty")
                else -> error("Unsupported service binder: ${binder.javaClass.name}")
            }
        }.onSuccess { service ->
            service.wifiSuspendHandler = { suspended ->
                ServiceState.machine.setWifiSuspended(service.currentRun(), suspended)
            }
            serviceState.value = Result.success(service)
        }.onFailure { error ->
            disconnect(error.message.orEmpty())
        }
    }

    override fun onServiceDisconnected(name: ComponentName?) {
        disconnect("Service disconnected")
    }

    override fun onBindingDied(name: ComponentName?) {
        disconnect("Service binding died")
    }

    override fun onNullBinding(name: ComponentName?) {
        disconnect("Service returned an empty binder")
    }

    private fun disconnect(message: String) {
        serviceState.value = Result.failure(IllegalStateException(message))
        onDisconnected(message)
    }

    private companion object {
        const val CONNECTION_TIMEOUT_MILLIS = 5_000L
        val mainHandler by lazy { Handler(Looper.getMainLooper()) }
    }
}
