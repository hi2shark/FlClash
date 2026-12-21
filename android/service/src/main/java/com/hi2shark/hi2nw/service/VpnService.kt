package com.hi2shark.hi2nw.service

import android.content.Intent
import android.content.pm.PackageManager
import android.net.ConnectivityManager
import android.net.IpPrefix
import android.net.Network
import android.net.ProxyInfo
import android.os.Binder
import android.os.Build
import android.os.IBinder
import android.os.ParcelFileDescriptor
import androidx.core.content.getSystemService
import com.hi2shark.hi2nw.common.AccessControlMode
import com.hi2shark.hi2nw.common.GlobalState
import com.hi2shark.hi2nw.common.RunId
import com.hi2shark.hi2nw.common.R as CommonR
import com.hi2shark.hi2nw.core.Core
import com.hi2shark.hi2nw.core.TunOptions
import com.hi2shark.hi2nw.service.models.VpnOptions
import com.hi2shark.hi2nw.service.models.configureTun
import com.hi2shark.hi2nw.service.models.routeExclusions
import com.hi2shark.hi2nw.service.models.tunMtu
import com.hi2shark.hi2nw.service.modules.ServiceModules
import com.hi2shark.hi2nw.service.modules.promoteToInitialForeground
import com.google.gson.Gson
import java.net.Inet6Address
import java.net.InetSocketAddress
import java.util.concurrent.ConcurrentHashMap
import android.net.VpnService as SystemVpnService

class VpnService : SystemVpnService(), ManagedService, RunResources {
    private val modules = ServiceModules(this)
    private val runs = ManagedRuns(this)
    private val wifiPolicy = WifiPolicy(runs, options = { runOptions })
    private val binder = LocalBinder()

    @Volatile
    override var wifiSuspendHandler: ((Boolean) -> Boolean)? = null

    override fun onDestroy() {
        try {
            runs.end()
            runOptions = null
        } finally {
            super.onDestroy()
        }
    }

    private val connectivity by lazy {
        getSystemService<ConnectivityManager>()
    }
    private val uidPackageNameMap = ConcurrentHashMap<Int, String>()
    private val underlyingLock = Any()
    private var underlyingAttached = false
    private val underlyingTracker = UnderlyingNetworkTracker<Network> { network ->
        runCatching { setUnderlyingNetworks(network?.let { arrayOf(it) }) }.getOrDefault(false)
    }
    private val underlyingListener: () -> Unit = { applyUnderlyingNetwork(NetworkObserver.physical?.network) }

    private fun resolveUid(
        protocol: Int,
        source: InetSocketAddress,
        target: InetSocketAddress,
    ): Int {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
            return -1
        }
        return connectivity?.getConnectionOwnerUid(protocol, source, target) ?: -1
    }

    private fun resolvePackage(uid: Int): String {
        val cached = uidPackageNameMap[uid]
        if (cached != null) return cached
        val packageName = packageManager
            .getPackagesForUid(uid)
            ?.firstOrNull()
            ?.takeIf { it.isNotEmpty() }
            .orEmpty()
        return uidPackageNameMap.putIfAbsent(uid, packageName) ?: packageName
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
        val service: VpnService
            get() = this@VpnService
    }

    override fun onBind(intent: Intent): IBinder? =
        if (intent.action == SystemVpnService.SERVICE_INTERFACE) {
            super.onBind(intent)
        } else {
            binder
        }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (runs.currentRun() == null) {
            runCatching { promoteToInitialForeground() }
                .onFailure { GlobalState.log("Unable to promote VPN foreground service: $it") }
        }
        // Android starts always-on VPN through this callback instead of FlClash's bound-service
        // path. Notify the app layer so it can restore Core and fully initialize the VPN service.
        if (intent?.action != ACTION_HOST_FOREGROUND_START) notifyVpnStartRequested()
        return START_STICKY
    }

    override fun onRevoke() {
        val revoked = try {
            runs.end()
        } finally {
            stopSelf()
        }
        revoked?.let(::notifyVpnRevoked)
    }

    override fun openTunnel(options: VpnOptions): Tunnel {
        val builder = Builder()
        val tun = options.configureTun(
            addAddress = { ip, prefix -> builder.addAddress(ip, prefix) },
            addRoute = { ip, prefix -> builder.addRoute(ip, prefix) },
            addDns = { builder.addDnsServer(it) },
            onIpv6Failure = { GlobalState.log("IPv6 VPN address rejected, disabling IPv6: $it") },
        )
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            options.routeExclusions()
                .filter { options.ipv6 || it.address !is Inet6Address }
                .forEach { builder.excludeRoute(IpPrefix(it.address, it.prefixLength)) }
        }
        val fd = with(builder) {
            setMtu(options.tunMtu)
            configureAccessControl(options)
            setSession(getString(CommonR.string.app_name))
            setBlocking(false)
            if (options.allowBypass) {
                allowBypass()
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q && options.systemProxy) {
                GlobalState.log("Enable VPN HTTP proxy")
                setHttpProxy(
                    ProxyInfo.buildDirectProxy(
                        LOCAL_HOST,
                        options.port,
                        options.bypassDomain,
                    ),
                )
            }
            establish()?.detachFd()
                ?: error("VPN establishment was rejected by the system")
        }
        return object : Tunnel {
            var adopted = false

            override fun attach() {
                adopted = true
                Core.startTun(
                    fd = fd,
                    protect = this@VpnService::protect,
                    resolveUid = this@VpnService::resolveUid,
                    resolvePackage = this@VpnService::resolvePackage,
                    options = TunOptions(
                        mtu = options.tunMtu,
                        address = tun.address,
                        dns = tun.dns,
                        congestionController = options.congestionController,
                    ),
                )
                startUnderlyingUpdates()
            }

            override fun detach() {
                stopUnderlyingUpdates()
                if (adopted) Core.stopTun() else closeDescriptor()
            }

            override fun discard() {
                stopUnderlyingUpdates()
                if (!adopted) closeDescriptor()
            }

            private fun closeDescriptor() {
                adopted = true
                ParcelFileDescriptor.adoptFd(fd).close()
            }

        }
    }

    private fun startUnderlyingUpdates() = synchronized(underlyingLock) {
        if (underlyingAttached) return
        underlyingAttached = true
        underlyingTracker.start()
        NetworkObserver.addListener(underlyingListener)
        applyUnderlyingNetwork(NetworkObserver.physical?.network)
    }

    private fun stopUnderlyingUpdates() {
        synchronized(underlyingLock) {
            if (!underlyingAttached) return
            underlyingAttached = false
            underlyingTracker.stop()
            NetworkObserver.removeListener(underlyingListener)
            runCatching { setUnderlyingNetworks(null) }
        }
    }

    private fun applyUnderlyingNetwork(network: Network?) = synchronized(underlyingLock) {
        if (!underlyingAttached) return
        underlyingTracker.update(network)
    }

    private fun Builder.configureAccessControl(options: VpnOptions) {
        val accessControl = options.accessControlProps
        if (!accessControl.enable) return
        when (accessControl.mode) {
            AccessControlMode.ACCEPT_SELECTED -> {
                (accessControl.acceptList + packageName).forEach { name ->
                    addApplication(name, ::addAllowedApplication)
                }
            }

            AccessControlMode.REJECT_SELECTED -> {
                (accessControl.rejectList - packageName).forEach { name ->
                    addApplication(name, ::addDisallowedApplication)
                }
            }
        }
    }

    // A selected package that was uninstalled since must not veto the whole tunnel.
    private fun addApplication(name: String, add: (String) -> Builder) {
        try {
            add(name)
        } catch (_: PackageManager.NameNotFoundException) {
            GlobalState.log("Access control skipped an uninstalled package: $name")
        }
    }

    @Volatile
    private var runOptions: VpnOptions? = null

    override fun start(run: RunId, options: VpnOptions, admitted: () -> Boolean) {
        runOptions = options
        try {
            runs.start(run, options, admitted)
        } catch (error: Exception) {
            runOptions = null
            throw error
        }
    }

    override fun holds(run: RunId): Boolean = runs.holds(run)

    override val isVpn = true

    override fun currentRun(): RunId? = runs.currentRun()

    override fun getWifiWatchStateJson(): String = Gson().toJson(
        modules.wifiWatchModule?.currentState(ServiceConfig.wifiSuspended.value)
            ?: WifiWatchState(suspended = ServiceConfig.wifiSuspended.value),
    )

    override fun setWifiSuspended(suspended: Boolean): Boolean = wifiPolicy.setSuspended(suspended)

    override fun stop() {
        try {
            runs.end()
            runOptions = null
        } finally {
            stopSelf()
        }
    }

    override fun startModules() = modules.start()

    override fun stopModules() = modules.stop()

    companion object {
        private const val LOCAL_HOST = "127.0.0.1"
    }
}
