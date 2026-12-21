package com.hi2shark.hi2nw.plugins

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.pm.PackageManager
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import android.net.NetworkRequest
import android.net.wifi.WifiInfo
import android.net.wifi.WifiManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.core.content.edit
import com.hi2shark.hi2nw.common.Components
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.MethodChannel.MethodCallHandler
import io.flutter.plugin.common.MethodChannel.Result
import io.flutter.plugin.common.PluginRegistry.RequestPermissionsResultListener
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors

class WifiSsidPlugin : FlutterPlugin, MethodCallHandler, ActivityAware {
    private lateinit var channel: MethodChannel
    private var context: Context? = null
    private var activity: Activity? = null
    private var wifiManager: WifiManager? = null
    private var connectivityManager: ConnectivityManager? = null
    private var activityBinding: ActivityPluginBinding? = null
    private var pendingPermissionResult: Result? = null
    private var pendingBackgroundPermissionResult: Result? = null
    private var rationaleBeforeRequest: Map<String, Boolean> = emptyMap()
    private var wifiNetworkCallback: ConnectivityManager.NetworkCallback? = null
    private val wifiInfoByNetwork = ConcurrentHashMap<Network, WifiInfo>()
    private val pendingSsidResults = mutableListOf<Result>()
    @Volatile
    private var hasPendingSsid = false
    private val mainHandler = Handler(Looper.getMainLooper())
    private var workerExecutor: ExecutorService? = null
    private var ssidTimeout: Runnable? = null

    private val permissionResultListener = RequestPermissionsResultListener { requestCode, _, _ ->
        when (requestCode) {
            REQUEST_CODE_LOCATION -> {
                val result = pendingPermissionResult ?: return@RequestPermissionsResultListener false
                pendingPermissionResult = null
                val currentActivity = activity
                if (currentActivity == null) {
                    result.error(ERROR_UNAVAILABLE, "Activity not available", null)
                    return@RequestPermissionsResultListener true
                }
                result.success(settleForegroundRequest(currentActivity))
                true
            }

            REQUEST_CODE_LOCATION_FOR_BACKGROUND -> {
                val result = pendingBackgroundPermissionResult
                    ?: return@RequestPermissionsResultListener false
                val currentActivity = activity
                if (currentActivity == null) {
                    pendingBackgroundPermissionResult = null
                    result.error(ERROR_UNAVAILABLE, "Activity not available", null)
                    return@RequestPermissionsResultListener true
                }
                if (hasForegroundLocation(currentActivity) && !hasBackgroundLocation(currentActivity)) {
                    requestBackgroundLocation(currentActivity)
                    return@RequestPermissionsResultListener true
                }
                pendingBackgroundPermissionResult = null
                result.success(settleForegroundRequest(currentActivity))
                true
            }

            REQUEST_CODE_BACKGROUND_LOCATION -> {
                val result = pendingBackgroundPermissionResult
                    ?: return@RequestPermissionsResultListener false
                pendingBackgroundPermissionResult = null
                val currentActivity = activity
                if (currentActivity == null) {
                    result.error(ERROR_UNAVAILABLE, "Activity not available", null)
                    return@RequestPermissionsResultListener true
                }
                result.success(settleBackgroundRequest(currentActivity))
                true
            }

            else -> false
        }
    }

    companion object {
        private const val CHANNEL_NAME = "${Components.PACKAGE_NAME}/wifi_ssid"
        private const val METHOD_GET_SSID = "getSsid"
        private const val METHOD_GET_CURRENT_WIFI_INFO = "getCurrentWifiInfo"
        private const val METHOD_CHECK_PERMISSION = "checkPermission"
        private const val METHOD_REQUEST_PERMISSION = "requestPermission"
        private const val METHOD_CHECK_BACKGROUND_PERMISSION = "checkBackgroundPermission"
        private const val METHOD_REQUEST_BACKGROUND_PERMISSION = "requestBackgroundPermission"
        private const val ERROR_UNAVAILABLE = "UNAVAILABLE"
        private const val ERROR_IN_PROGRESS = "IN_PROGRESS"
        // Every plugin on the activity sees every result; stay clear of the app's codes.
        private const val REQUEST_CODE_LOCATION = 2101
        private const val REQUEST_CODE_BACKGROUND_LOCATION = 2102
        private const val REQUEST_CODE_LOCATION_FOR_BACKGROUND = 2103
        private const val DENIED_PERMISSIONS_PREFERENCES = "wifi_ssid_denied_permissions"
        private const val SSID_TIMEOUT_MILLIS = 3_000L

        // Values must match the WifiSsidPermission index in `native`
        private const val PERMISSION_GRANTED = 0
        private const val PERMISSION_DENIED = 1
        private const val PERMISSION_PERMANENTLY_DENIED = 2

        private const val INVALID_RSSI = -127
    }

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        context = binding.applicationContext
        channel = MethodChannel(binding.binaryMessenger, CHANNEL_NAME)
        channel.setMethodCallHandler(this)
        wifiManager = binding.applicationContext.getSystemService(Context.WIFI_SERVICE) as? WifiManager
        connectivityManager = binding.applicationContext.getSystemService(
            Context.CONNECTIVITY_SERVICE,
        ) as? ConnectivityManager
        workerExecutor = Executors.newSingleThreadExecutor { runnable ->
            Thread(runnable, "WifiSsidWorker").apply { isDaemon = true }
        }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        completePendingSsidResults(
            errorMessage = "Plugin detached before SSID lookup completed",
        )
        channel.setMethodCallHandler(null)
        unregisterWifiNetworkCallback()
        workerExecutor?.shutdownNow()
        workerExecutor = null
        detachFromActivity(cancelPermissionRequest = true)
        context = null
        wifiManager = null
        connectivityManager = null
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        activityBinding?.removeRequestPermissionsResultListener(permissionResultListener)
        activityBinding = binding
        activity = binding.activity
        binding.addRequestPermissionsResultListener(permissionResultListener)
    }

    override fun onDetachedFromActivityForConfigChanges() {
        detachFromActivity(cancelPermissionRequest = false)
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) {
        onAttachedToActivity(binding)
    }

    override fun onDetachedFromActivity() {
        detachFromActivity(cancelPermissionRequest = true)
    }

    override fun onMethodCall(call: MethodCall, result: Result) {
        when (call.method) {
            METHOD_GET_SSID -> getSsid(result)
            METHOD_GET_CURRENT_WIFI_INFO -> getCurrentWifiInfo(result)
            METHOD_CHECK_PERMISSION -> checkPermission(result)
            METHOD_REQUEST_PERMISSION -> requestPermission(result)
            METHOD_CHECK_BACKGROUND_PERMISSION -> checkBackgroundPermission(result)
            METHOD_REQUEST_BACKGROUND_PERMISSION -> requestBackgroundPermission(result)
            else -> result.notImplemented()
        }
    }

    private fun checkPermission(result: Result) {
        val ctx = context ?: run {
            result.error(ERROR_UNAVAILABLE, "Context not available", null)
            return
        }
        forgetGrantedDenials(ctx)
        result.success(
            if (hasForegroundLocation(ctx)) PERMISSION_GRANTED else PERMISSION_DENIED,
        )
    }

    private fun requestPermission(result: Result) {
        val act = activity ?: run {
            result.error(ERROR_UNAVAILABLE, "Activity not available", null)
            return
        }
        val ctx = context ?: run {
            result.error(ERROR_UNAVAILABLE, "Context not available", null)
            return
        }
        if (hasForegroundLocation(ctx)) {
            forgetGrantedDenials(ctx)
            result.success(PERMISSION_GRANTED)
            return
        }
        if (pendingPermissionResult != null || pendingBackgroundPermissionResult != null) {
            result.error(ERROR_IN_PROGRESS, "A permission request is already active", null)
            return
        }
        pendingPermissionResult = result
        requestForegroundLocation(act, REQUEST_CODE_LOCATION)
    }

    private fun checkBackgroundPermission(result: Result) {
        val ctx = context ?: run {
            result.error(ERROR_UNAVAILABLE, "Context not available", null)
            return
        }
        forgetGrantedDenials(ctx)
        result.success(
            if (hasBackgroundLocation(ctx)) PERMISSION_GRANTED else PERMISSION_DENIED,
        )
    }

    private fun requestBackgroundPermission(result: Result) {
        val act = activity ?: run {
            result.error(ERROR_UNAVAILABLE, "Activity not available", null)
            return
        }
        val ctx = context ?: run {
            result.error(ERROR_UNAVAILABLE, "Context not available", null)
            return
        }
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
            result.success(PERMISSION_GRANTED)
            return
        }
        if (hasBackgroundLocation(ctx)) {
            forgetGrantedDenials(ctx)
            result.success(PERMISSION_GRANTED)
            return
        }
        if (pendingPermissionResult != null || pendingBackgroundPermissionResult != null) {
            result.error(ERROR_IN_PROGRESS, "A permission request is already active", null)
            return
        }
        pendingBackgroundPermissionResult = result
        when {
            hasForegroundLocation(ctx) -> requestBackgroundLocation(act)
            Build.VERSION.SDK_INT == Build.VERSION_CODES.Q -> launchPermissionRequest(
                act,
                arrayOf(
                    Manifest.permission.ACCESS_FINE_LOCATION,
                    Manifest.permission.ACCESS_COARSE_LOCATION,
                    Manifest.permission.ACCESS_BACKGROUND_LOCATION,
                ),
                REQUEST_CODE_BACKGROUND_LOCATION,
            )
            else -> requestForegroundLocation(act, REQUEST_CODE_LOCATION_FOR_BACKGROUND)
        }
    }

    private fun requestForegroundLocation(activity: Activity, requestCode: Int) {
        launchPermissionRequest(
            activity,
            arrayOf(
                Manifest.permission.ACCESS_FINE_LOCATION,
                Manifest.permission.ACCESS_COARSE_LOCATION,
            ),
            requestCode,
        )
    }

    private fun requestBackgroundLocation(activity: Activity) {
        launchPermissionRequest(
            activity,
            arrayOf(Manifest.permission.ACCESS_BACKGROUND_LOCATION),
            REQUEST_CODE_BACKGROUND_LOCATION,
        )
    }

    private fun launchPermissionRequest(
        activity: Activity,
        permissions: Array<String>,
        requestCode: Int,
    ) {
        rationaleBeforeRequest = permissions.associateWith {
            ActivityCompat.shouldShowRequestPermissionRationale(activity, it)
        }
        ActivityCompat.requestPermissions(activity, permissions, requestCode)
    }

    private fun settleForegroundRequest(activity: Activity): Int {
        val rationaleBefore = rationaleBeforeRequest
        rationaleBeforeRequest = emptyMap()
        refreshWifiNetworkCallback()
        forgetGrantedDenials(activity)
        if (hasForegroundLocation(activity)) {
            return PERMISSION_GRANTED
        }
        val permission = Manifest.permission.ACCESS_FINE_LOCATION
        return resolveDenial(activity, permission, rationaleBefore[permission] == true)
    }

    private fun settleBackgroundRequest(activity: Activity): Int {
        val rationaleBefore = rationaleBeforeRequest
        rationaleBeforeRequest = emptyMap()
        refreshWifiNetworkCallback()
        forgetGrantedDenials(activity)
        if (hasBackgroundLocation(activity)) {
            return PERMISSION_GRANTED
        }
        val permission = Manifest.permission.ACCESS_BACKGROUND_LOCATION
        return resolveDenial(activity, permission, rationaleBefore[permission] == true)
    }

    // Rationale is false both before the first prompt and after a permanent denial;
    // how it moved across the request and a persisted earlier denial tell them apart.
    private fun resolveDenial(
        activity: Activity,
        permission: String,
        rationaleBefore: Boolean,
    ): Int {
        val preferences = deniedPermissions(activity)
        val deniedBefore = preferences.getBoolean(permission, false)
        if (ActivityCompat.shouldShowRequestPermissionRationale(activity, permission)) {
            preferences.edit { putBoolean(permission, true) }
            return PERMISSION_DENIED
        }
        if (rationaleBefore) {
            preferences.edit { putBoolean(permission, true) }
            return PERMISSION_PERMANENTLY_DENIED
        }
        return if (deniedBefore) PERMISSION_PERMANENTLY_DENIED else PERMISSION_DENIED
    }

    private fun forgetGrantedDenials(context: Context) {
        val preferences = deniedPermissions(context)
        val granted = preferences.all.keys.filter { isGranted(context, it) }
        if (granted.isNotEmpty()) {
            preferences.edit { granted.forEach(::remove) }
        }
    }

    private fun deniedPermissions(context: Context) =
        context.getSharedPreferences(DENIED_PERMISSIONS_PREFERENCES, Context.MODE_PRIVATE)

    private fun isGranted(context: Context, permission: String): Boolean =
        ContextCompat.checkSelfPermission(context, permission) == PackageManager.PERMISSION_GRANTED

    private fun hasForegroundLocation(context: Context): Boolean =
        isGranted(context, Manifest.permission.ACCESS_FINE_LOCATION) ||
            (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q &&
                isGranted(context, Manifest.permission.ACCESS_COARSE_LOCATION))

    private fun hasBackgroundLocation(context: Context): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.Q ||
            isGranted(context, Manifest.permission.ACCESS_BACKGROUND_LOCATION)

    private fun getSsid(result: Result) {
        val ctx = context ?: run {
            result.error(ERROR_UNAVAILABLE, "Context not available", null)
            return
        }
        if (!hasForegroundLocation(ctx) || !hasWifiTransport()) {
            result.success(null)
            return
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            if (connectivityManager == null) {
                result.error(ERROR_UNAVAILABLE, "ConnectivityManager not available", null)
                return
            }
            val ssid = currentSsid()
            if (ssid != null) {
                result.success(ssid)
                return
            }
            pendingSsidResults.add(result)
            hasPendingSsid = true
            if (!registerWifiNetworkCallback()) {
                completePendingSsidResults(ssid = null)
                return
            }
            scheduleSsidTimeout()
            return
        }

        val wm = wifiManager ?: run {
            result.error(ERROR_UNAVAILABLE, "WifiManager not available", null)
            return
        }
        runOffMainThread(
            work = {
                @Suppress("DEPRECATION")
                normalizeSsid(wm.connectionInfo?.ssid)
            },
            onResult = { ssid -> result.success(ssid) },
        )
    }

    private fun runOffMainThread(
        work: () -> Any?,
        onResult: (Any?) -> Unit,
    ) {
        val executor = workerExecutor
        if (executor == null || executor.isShutdown) {
            onResult(null)
            return
        }
        runCatching {
            executor.execute {
                val value = runCatching(work).getOrNull()
                mainHandler.post { onResult(value) }
            }
        }.onFailure {
            onResult(null)
        }
    }

    private fun currentSsid(): String? {
        val activeNetwork = connectivityManager?.activeNetwork
        val info = activeNetwork?.let(wifiInfoByNetwork::get)
            ?: wifiInfoByNetwork.values.firstOrNull()
        return normalizeSsid(info?.ssid)
    }

    private fun normalizeSsid(ssid: String?): String? {
        val normalized = ssid?.removeSurrounding("\"")
        return normalized?.takeIf {
            it.isNotEmpty() && it != WifiManager.UNKNOWN_SSID && it != "0x"
        }
    }

    private fun getCurrentWifiInfo(result: Result) {
        runOffMainThread(
            work = {
                val status = currentWifiInfo() ?: return@runOffMainThread null
                mapOf(
                    "ssid" to status.ssid,
                    "rssi" to status.rssi,
                )
            },
            onResult = { payload -> result.success(payload) },
        )
    }

    private fun currentWifiInfo(): WifiConnectionSnapshot? {
        if (!hasWifiTransport()) {
            return null
        }
        val cachedInfo = connectivityManager?.activeNetwork?.let(wifiInfoByNetwork::get)
            ?: wifiInfoByNetwork.values.firstOrNull()
        val cachedSsid = normalizeSsid(cachedInfo?.ssid)
        val cachedRssi = resolveRssi(cachedInfo) ?: readSignalStrengthFromAllNetworks()
        val fallback = if (cachedSsid == null || cachedRssi == null) {
            readWifiManagerStatus()
        } else {
            null
        }
        val ssid = cachedSsid ?: fallback?.ssid
        val rssi = cachedRssi ?: fallback?.rssi
        if (ssid == null && rssi == null) {
            return null
        }
        return WifiConnectionSnapshot(ssid = ssid, rssi = rssi)
    }

    @Suppress("DEPRECATION")
    private fun hasWifiTransport(): Boolean {
        val cm = connectivityManager ?: return false
        return runCatching {
            cm.allNetworks.any { network ->
                cm.getNetworkCapabilities(network)
                    ?.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) == true
            }
        }.getOrDefault(false)
    }

    @Suppress("DEPRECATION")
    private fun readWifiManagerStatus(): WifiConnectionSnapshot? {
        val ctx = context ?: return null
        if (!hasForegroundLocation(ctx)) {
            return null
        }
        val info = runCatching { wifiManager?.connectionInfo }.getOrNull()
            ?: return null
        val ssid = normalizeSsid(info.ssid)
        val rssi = resolveRssi(info)
        if (ssid == null && rssi == null) {
            return null
        }
        return WifiConnectionSnapshot(ssid = ssid, rssi = rssi)
    }

    private fun readSignalStrengthFromAllNetworks(): Int? {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
            return null
        }
        val cm = connectivityManager ?: return null
        @Suppress("DEPRECATION")
        for (network in cm.allNetworks) {
            val rssi = cm.getNetworkCapabilities(network)
                ?.takeIf { it.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) }
                ?.signalStrength
                ?.takeIf { it != NetworkCapabilities.SIGNAL_STRENGTH_UNSPECIFIED }
            if (rssi != null) {
                return rssi
            }
        }
        return null
    }

    private fun refreshWifiNetworkCallback() {
        unregisterWifiNetworkCallback()
        if (hasPendingSsid) {
            registerWifiNetworkCallback()
        }
    }

    private fun registerWifiNetworkCallback(): Boolean {
        val ctx = context ?: return false
        if (!hasForegroundLocation(ctx)) {
            unregisterWifiNetworkCallback()
            return false
        }
        if (wifiNetworkCallback != null) {
            return true
        }
        val cm = connectivityManager ?: return false
        val callback = createWifiNetworkCallback()
        val request = NetworkRequest.Builder()
            .addTransportType(NetworkCapabilities.TRANSPORT_WIFI)
            .build()
        return runCatching { cm.registerNetworkCallback(request, callback) }
            .onSuccess { wifiNetworkCallback = callback }
            .isSuccess
    }

    private fun createWifiNetworkCallback(): ConnectivityManager.NetworkCallback {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            object : ConnectivityManager.NetworkCallback(FLAG_INCLUDE_LOCATION_INFO) {
                override fun onCapabilitiesChanged(
                    network: Network,
                    capabilities: NetworkCapabilities,
                ) {
                    handleCapabilitiesChanged(network, capabilities)
                }

                override fun onLost(network: Network) {
                    wifiInfoByNetwork.remove(network)
                }
            }
        } else {
            object : ConnectivityManager.NetworkCallback() {
                override fun onCapabilitiesChanged(
                    network: Network,
                    capabilities: NetworkCapabilities,
                ) {
                    handleCapabilitiesChanged(network, capabilities)
                }

                override fun onLost(network: Network) {
                    wifiInfoByNetwork.remove(network)
                }
            }
        }
    }

    private fun handleCapabilitiesChanged(network: Network, capabilities: NetworkCapabilities) {
        val wifiInfo = capabilities.transportInfo as? WifiInfo
        if (wifiInfo == null) {
            wifiInfoByNetwork.remove(network)
        } else {
            wifiInfoByNetwork[network] = wifiInfo
        }
        if (!hasPendingSsid) {
            return
        }
        currentSsid()?.let { ssid ->
            mainHandler.post {
                completePendingSsidResults(ssid = ssid)
            }
        }
    }

    private fun scheduleSsidTimeout() {
        if (ssidTimeout != null) {
            return
        }
        val timeout = Runnable {
            ssidTimeout = null
            completePendingSsidResults(ssid = currentSsid())
        }
        ssidTimeout = timeout
        mainHandler.postDelayed(timeout, SSID_TIMEOUT_MILLIS)
    }

    private fun completePendingSsidResults(
        ssid: String? = null,
        errorMessage: String? = null,
    ) {
        val timeout = ssidTimeout
        ssidTimeout = null
        if (timeout != null) {
            mainHandler.removeCallbacks(timeout)
        }
        val results = pendingSsidResults.toList()
        pendingSsidResults.clear()
        hasPendingSsid = false
        unregisterWifiNetworkCallback()
        results.forEach { result ->
            if (errorMessage == null) {
                result.success(ssid)
            } else {
                result.error(ERROR_UNAVAILABLE, errorMessage, null)
            }
        }
    }

    private fun unregisterWifiNetworkCallback() {
        val callback = wifiNetworkCallback
        wifiNetworkCallback = null
        if (callback != null) {
            connectivityManager?.let { manager ->
                runCatching { manager.unregisterNetworkCallback(callback) }
            }
        }
        wifiInfoByNetwork.clear()
    }

    private fun resolveRssi(info: WifiInfo?): Int? {
        return info?.rssi?.takeIf { it != INVALID_RSSI }
    }

    private data class WifiConnectionSnapshot(
        val ssid: String?,
        val rssi: Int?,
    )

    private fun detachFromActivity(cancelPermissionRequest: Boolean) {
        activityBinding?.removeRequestPermissionsResultListener(permissionResultListener)
        activityBinding = null
        activity = null
        if (cancelPermissionRequest) {
            rationaleBeforeRequest = emptyMap()
            completePendingPermissionRequest(
                "Activity detached before permission request completed",
            )
        }
    }

    private fun completePendingPermissionRequest(message: String) {
        pendingPermissionResult?.error(ERROR_UNAVAILABLE, message, null)
        pendingPermissionResult = null
        pendingBackgroundPermissionResult?.error(ERROR_UNAVAILABLE, message, null)
        pendingBackgroundPermissionResult = null
    }
}
