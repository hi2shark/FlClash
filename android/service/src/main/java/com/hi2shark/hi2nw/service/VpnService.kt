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
import com.hi2shark.hi2nw.service.models.addRoutes
import com.hi2shark.hi2nw.service.models.routeExclusions
import com.hi2shark.hi2nw.service.models.toCIDR
import com.hi2shark.hi2nw.service.models.tunMtu
import com.hi2shark.hi2nw.service.modules.ServiceModules
import com.hi2shark.hi2nw.service.modules.promoteToInitialForeground
import com.hi2shark.hi2nw.service.WifiWatchState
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

    private val VpnOptions.tunAddress
        get(): List<String> = buildList {
            add(IPV4_ADDRESS)
            if (ipv6) add(IPV6_ADDRESS)
        }

    private val VpnOptions.tunDns
        get(): List<String> {
            if (!dnsEnable) return emptyList()
            if (dnsHijacking) {
                return listOf(NET_ANY)
            }
            return buildList {
                add(DNS)
                if (ipv6) add(DNS6)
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
        val fd = with(Builder()) {
            addAddressAndRoutes(options)
            addDnsServers(options)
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
                        address = options.tunAddress,
                        dns = options.tunDns,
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

    private fun Builder.addAddressAndRoutes(options: VpnOptions) {
        val ipv4Address = IPV4_ADDRESS.toCIDR()
        addAddress(ipv4Address.address, ipv4Address.prefixLength)
        if (options.ipv6) {
            try {
                val ipv6Address = IPV6_ADDRESS.toCIDR()
                addAddress(ipv6Address.address, ipv6Address.prefixLength)
            } catch (_: Exception) {
                GlobalState.log("IPv6 VPN address is not supported")
            }
        }
        options.addRoutes { address, prefix -> addRoute(address, prefix) }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            options.routeExclusions()
                .filter { options.ipv6 || it.address !is Inet6Address }
                .forEach { excludeRoute(IpPrefix(it.address, it.prefixLength)) }
        }
    }

    private fun Builder.addDnsServers(options: VpnOptions) {
        if (!options.dnsEnable) return
        addDnsServer(DNS)
        if (options.ipv6) {
            addDnsServer(DNS6)
        }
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
        // mihomo's own TUN default: 198.18.0.0/15 is benchmarking space no LAN
        // uses, and its fake-ip pool starts at .4, past this /30.
        private const val IPV4_ADDRESS = "198.18.0.1/30"
        private const val IPV6_ADDRESS = "fdfe:dcba:9876::1/126"
        private const val DNS = "198.18.0.2"
        private const val DNS6 = "fdfe:dcba:9876::2"
        private const val NET_ANY = "0.0.0.0"
        private const val LOCAL_HOST = "127.0.0.1"
    }
}
