package com.hi2shark.hi2nw.plugins

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.Context.MODE_PRIVATE
import android.content.pm.PackageManager
import android.net.VpnService
import android.os.Build
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import com.hi2shark.hi2nw.VpnConsentRequest
import com.hi2shark.hi2nw.common.PendingCallback
import com.hi2shark.hi2nw.packages.PackageResolver

internal class AppPermissionBridge(
    private val application: Context,
    private val packageResolver: () -> PackageResolver,
    private val currentActivity: () -> Activity?,
    private val onMainThread: (() -> Unit) -> Unit,
) {
    private val vpnConsent = VpnConsent {
        val intent = VpnService.prepare(application)
        val activity = currentActivity()
        when {
            intent == null -> VpnPreparation.GRANTED
            activity == null -> VpnPreparation.UNAVAILABLE
            else -> {
                @Suppress("DEPRECATION")
                activity.startActivityForResult(intent, VPN_PERMISSION_REQUEST_CODE)
                VpnPreparation.SHOWN
            }
        }
    }

    private val requestNotificationCallback = PendingCallback<Boolean>()

    private val requestInstalledAppsCallback = PendingCallback<Boolean>()

    private val requestLocalNetworkCallback = PendingCallback<Boolean>()

    private var isRequestingNotificationPermission = false

    private var isRequestingLocalNetworkPermission = false

    private val promptPreferences by lazy {
        application.getSharedPreferences("permission_requests", MODE_PRIVATE)
    }

    private val skipNotificationPermissionRequest
        get() = promptPreferences.getBoolean(NOTIFICATION_PROMPTED, false)

    private val skipLocalNetworkPermissionRequest
        get() = promptPreferences.getBoolean(LOCAL_NETWORK_PROMPTED, false)

    fun requestNotificationPermission(callback: (Boolean) -> Unit) = onMainThread {
        requestNotificationCallback.replace(callback, supersededValue = false)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            val permission = ContextCompat.checkSelfPermission(
                application,
                Manifest.permission.POST_NOTIFICATIONS,
            )
            if (permission == PackageManager.PERMISSION_GRANTED || skipNotificationPermissionRequest) {
                resolveNotification(true)
                return@onMainThread
            }
            if (isRequestingNotificationPermission) {
                return@onMainThread
            }
            isRequestingNotificationPermission = true
            currentActivity()?.let {
                ActivityCompat.requestPermissions(
                    it,
                    arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                    NOTIFICATION_PERMISSION_REQUEST_CODE,
                )
            } ?: resolveNotification(true)
            return@onMainThread
        }
        resolveNotification(true)
    }

    fun requestLocalNetworkPermission(callback: (Boolean) -> Unit) = onMainThread {
        requestLocalNetworkCallback.replace(callback, supersededValue = false)
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.CINNAMON_BUN || hasLocalNetworkPermission()) {
            resolveLocalNetwork(true)
            return@onMainThread
        }
        if (skipLocalNetworkPermissionRequest) {
            resolveLocalNetwork(false)
            return@onMainThread
        }
        if (isRequestingLocalNetworkPermission) {
            return@onMainThread
        }
        val activity = currentActivity()
        if (activity == null) {
            resolveLocalNetwork(false)
            return@onMainThread
        }
        isRequestingLocalNetworkPermission = true
        ActivityCompat.requestPermissions(
            activity,
            arrayOf(Manifest.permission.ACCESS_LOCAL_NETWORK),
            LOCAL_NETWORK_PERMISSION_REQUEST_CODE,
        )
    }

    fun requestInstalledAppsPermission(callback: (Boolean) -> Unit) = onMainThread {
        requestInstalledAppsCallback.replace(callback, supersededValue = false)
        val activity = currentActivity()
        if (packageResolver().hasInstalledAppsPermission()) {
            resolveInstalledApps(true)
            return@onMainThread
        }
        if (activity == null) {
            resolveInstalledApps(false)
            return@onMainThread
        }
        ActivityCompat.requestPermissions(
            activity,
            arrayOf(PackageResolver.GET_INSTALLED_APPS),
            INSTALLED_APPS_PERMISSION_REQUEST_CODE,
        )
    }

    fun prepareVpn(request: VpnConsentRequest) = onMainThread {
        vpnConsent.request(request)
    }

    fun cancelAll() {
        vpnConsent.cancelAll()
        resolveNotification(false)
        resolveLocalNetwork(false)
        resolveInstalledApps(false)
    }

    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode != VPN_PERMISSION_REQUEST_CODE) {
            return false
        }
        vpnConsent.onResult(resultCode == Activity.RESULT_OK)
        return true
    }

    fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<String>,
        grantResults: IntArray,
    ): Boolean = when (requestCode) {
        NOTIFICATION_PERMISSION_REQUEST_CODE -> {
            promptPreferences.edit().putBoolean(NOTIFICATION_PROMPTED, true).apply()
            resolveNotification(true)
            true
        }

        INSTALLED_APPS_PERMISSION_REQUEST_CODE -> {
            resolveInstalledApps(isPermissionGranted(grantResults))
            true
        }

        LOCAL_NETWORK_PERMISSION_REQUEST_CODE -> {
            promptPreferences.edit().putBoolean(LOCAL_NETWORK_PROMPTED, true).apply()
            resolveLocalNetwork(isPermissionGranted(grantResults))
            true
        }

        else -> false
    }

    private fun hasLocalNetworkPermission(): Boolean = ContextCompat.checkSelfPermission(
        application,
        Manifest.permission.ACCESS_LOCAL_NETWORK,
    ) == PackageManager.PERMISSION_GRANTED

    private fun resolveNotification(shouldStart: Boolean) {
        isRequestingNotificationPermission = false
        requestNotificationCallback.resolve(shouldStart)
    }

    private fun resolveLocalNetwork(granted: Boolean) {
        isRequestingLocalNetworkPermission = false
        requestLocalNetworkCallback.resolve(granted)
    }

    private fun resolveInstalledApps(granted: Boolean) {
        if (granted) {
            packageResolver().invalidate()
        }
        requestInstalledAppsCallback.resolve(granted)
    }

    internal companion object {
        const val VPN_PERMISSION_REQUEST_CODE = 1001
        const val NOTIFICATION_PERMISSION_REQUEST_CODE = 1002
        const val INSTALLED_APPS_PERMISSION_REQUEST_CODE = 1003
        const val LOCAL_NETWORK_PERMISSION_REQUEST_CODE = 1004
        private const val NOTIFICATION_PROMPTED = "notification_prompted"
        private const val LOCAL_NETWORK_PROMPTED = "local_network_prompted"

        fun isPermissionGranted(grantResults: IntArray): Boolean =
            grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
    }
}
