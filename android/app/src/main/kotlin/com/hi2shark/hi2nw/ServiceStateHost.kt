package com.hi2shark.hi2nw

import android.net.VpnService
import com.hi2shark.hi2nw.common.GlobalState
import com.hi2shark.hi2nw.models.SharedState
import com.hi2shark.hi2nw.plugins.AppPlugin
import com.hi2shark.hi2nw.plugins.ServicePlugin
import com.hi2shark.hi2nw.plugins.ServiceChannel
import com.hi2shark.hi2nw.service.ServiceConfig
import com.hi2shark.hi2nw.service.models.NotificationParams
import io.flutter.embedding.engine.FlutterEngine
import kotlinx.coroutines.CoroutineScope
import java.util.concurrent.atomic.AtomicBoolean

/**
 * The machine owns the arbitration and the transitions; this is only the part that cannot run on a
 * plain JVM, so unit tests can drive the state machine with an in-memory implementation.
 */
internal interface ServiceStateHost {
    val scope: CoroutineScope
    val runner: ServiceRunner
    val homeDirPath: String
    val sdkInt: Int

    fun log(message: String)

    fun showToast(message: String)

    fun updateNotificationParams(params: NotificationParams)

    fun updateMitm(enabled: Boolean)

    fun updateWifiSuspended(suspended: Boolean) {}

    fun updateSuspendOnWifiSsids(ssids: Set<String>) {}

    fun loadSharedState(): SharedState

    fun isVpnPermissionGranted(): Boolean

    fun channel(): ServiceChannel?

    fun app(): AppGateway?

    fun notifyStopped(stillCurrent: () -> Boolean)

    suspend fun quickSetup(initParams: String, setupParams: String): Result<String>
}

internal interface AppGateway {
    fun requestNotificationPermission(callback: (Boolean) -> Unit)

    fun requestLocalNetworkPermission(callback: (Boolean) -> Unit)

    fun prepareVpn(request: VpnConsentRequest)
}

/** One start's wait for VPN consent. It settles once; the main thread shows no dialog for it after. */
internal class VpnConsentRequest(private val answer: (Boolean) -> Unit) {
    private val settled = AtomicBoolean()

    val isLive: Boolean
        get() = !settled.get()

    fun settle(granted: Boolean) {
        if (withdraw()) answer(granted)
    }

    fun withdraw(): Boolean = settled.compareAndSet(false, true)

    fun refuse() = answer(false)
}

internal object AndroidServiceStateHost : ServiceStateHost {
    private class FlutterAttachment(
        val engine: FlutterEngine,
        val servicePlugin: ServicePlugin?,
    )

    @Volatile
    private var attachment: FlutterAttachment? = null

    override val scope: CoroutineScope
        get() = GlobalState

    override val runner: ServiceRunner
        get() = ServiceController.runner

    override val homeDirPath: String
        get() = GlobalState.application.filesDir.path

    override val sdkInt: Int
        get() = android.os.Build.VERSION.SDK_INT

    fun attachFlutterEngine(engine: FlutterEngine) {
        if (attachment?.engine === engine) return
        switchTo(FlutterAttachment(engine, engine.plugin<ServicePlugin>()))
    }

    fun detachFlutterEngine(engine: FlutterEngine) {
        if (attachment?.engine === engine) switchTo(null)
    }

    private fun switchTo(next: FlutterAttachment?) {
        ServiceState.machine.changeAttachment { attachment = next }?.detach()
    }

    override fun log(message: String) = GlobalState.log(message)

    override fun showToast(message: String) = GlobalState.application.showToast(message)

    override fun updateNotificationParams(params: NotificationParams) =
        ServiceConfig.updateNotificationParams(params)

    override fun updateMitm(enabled: Boolean) = ServiceConfig.updateMitm(enabled)

    override fun updateWifiSuspended(suspended: Boolean) {
        ServiceConfig.updateWifiSuspended(suspended)
        ServiceController.runner.connectedService()?.publishWifiWatchState()
    }

    override fun updateSuspendOnWifiSsids(ssids: Set<String>) =
        ServiceConfig.updateSuspendOnWifiSsids(ssids)

    override fun loadSharedState(): SharedState = GlobalState.application.sharedState

    override fun isVpnPermissionGranted(): Boolean =
        VpnService.prepare(GlobalState.application) == null

    override fun channel() = attachment?.servicePlugin?.serviceChannel

    override fun app(): AppGateway? = attachment?.engine?.plugin<AppPlugin>()?.let { plugin ->
        object : AppGateway {
            override fun requestNotificationPermission(callback: (Boolean) -> Unit) =
                plugin.requestNotificationPermission(callback)

            override fun requestLocalNetworkPermission(callback: (Boolean) -> Unit) =
                plugin.requestLocalNetworkPermission(callback)

            override fun prepareVpn(request: VpnConsentRequest) = plugin.prepareVpn(request)
        }
    }

    override fun notifyStopped(stillCurrent: () -> Boolean) {
        channel()?.notifyStopped(stillCurrent)
    }

    override suspend fun quickSetup(initParams: String, setupParams: String): Result<String> =
        ServiceController.quickSetup(initParams, setupParams)
}
