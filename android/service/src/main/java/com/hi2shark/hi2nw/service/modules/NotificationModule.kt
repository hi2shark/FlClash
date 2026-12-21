package com.hi2shark.hi2nw.service.modules

import android.app.Notification.FOREGROUND_SERVICE_IMMEDIATE
import android.app.NotificationManager
import android.app.Service
import android.app.Service.STOP_FOREGROUND_REMOVE
import android.content.Intent
import android.os.Build
import android.os.PowerManager
import androidx.core.app.NotificationCompat
import androidx.core.content.getSystemService
import com.hi2shark.hi2nw.common.Components
import com.hi2shark.hi2nw.common.GlobalState
import com.hi2shark.hi2nw.common.QuickAction
import com.hi2shark.hi2nw.common.ensureNotificationChannel
import com.hi2shark.hi2nw.common.quickIntent
import com.hi2shark.hi2nw.common.receiveBroadcastFlow
import com.hi2shark.hi2nw.common.startForeground
import com.hi2shark.hi2nw.common.toPendingIntent
import com.hi2shark.hi2nw.service.R
import com.hi2shark.hi2nw.service.ServiceConfig
import com.hi2shark.hi2nw.service.idleSpeedText
import com.hi2shark.hi2nw.service.speedTexts
import com.hi2shark.hi2nw.service.models.NotificationParams
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.collectLatest
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.distinctUntilChanged
import kotlinx.coroutines.flow.flatMapLatest
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.flow.onStart
import kotlinx.coroutines.launch

private data class ExtendedNotificationParams(
    val title: String,
    val stopText: String,
    val showStopAction: Boolean,
    val contentText: String,
)

private fun NotificationParams.extended(speedText: String, suspended: Boolean) =
    ExtendedNotificationParams(
        title = title,
        stopText = stopText,
        showStopAction = showStopAction,
        contentText = if (suspended) suspendedText else speedText,
    )

internal fun Service.promoteToInitialForeground() {
    val params = ServiceConfig.notificationParams.value.extended(idleSpeedText, ServiceConfig.wifiSuspended.value)
    startForeground(buildServiceNotification(createNotificationBuilder(), params))
}

private fun Service.createNotificationBuilder(): NotificationCompat.Builder {
    val intent = Intent().setComponent(Components.mainActivity)
    return NotificationCompat.Builder(this, GlobalState.NOTIFICATION_CHANNEL).apply {
        setSmallIcon(R.drawable.ic_service)
        setContentTitle("HI2NW")
        setContentIntent(intent.toPendingIntent)
        setPriority(NotificationCompat.PRIORITY_LOW)
        setCategory(NotificationCompat.CATEGORY_SERVICE)
        setOngoing(true)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            foregroundServiceBehavior = FOREGROUND_SERVICE_IMMEDIATE
        }
        setShowWhen(true)
        setOnlyAlertOnce(true)
    }
}

private fun buildServiceNotification(
    builder: NotificationCompat.Builder,
    params: ExtendedNotificationParams,
    rebuildActions: Boolean = true,
): android.app.Notification = with(builder) {
    setContentTitle(params.title)
    setContentText(params.contentText)
    if (rebuildActions) {
        clearActions()
        if (params.showStopAction) {
            addAction(0, params.stopText, QuickAction.STOP.quickIntent.toPendingIntent)
        }
    }
    build()
}

@OptIn(ExperimentalCoroutinesApi::class)
internal class NotificationModule(
    private val service: Service,
    private val scope: CoroutineScope,
) : ServiceModule {
    override fun start() {
        service.ensureNotificationChannel()
        update(ServiceConfig.notificationParams.value.extended(idleSpeedText, ServiceConfig.wifiSuspended.value))
        // Some ROMs drop updates behind the keyguard, so unlock and block-state
        // changes repost even when no new traffic arrives.
        val screenEvents = service.receiveBroadcastFlow(exported = true) {
            addAction(Intent.ACTION_SCREEN_ON)
            addAction(Intent.ACTION_SCREEN_OFF)
            addAction(Intent.ACTION_USER_PRESENT)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                addAction(NotificationManager.ACTION_APP_BLOCK_STATE_CHANGED)
            }
        }.map { intent -> intent.action != Intent.ACTION_SCREEN_OFF }
            .onStart { emit(isScreenOn()) }
        scope.launch {
            ServiceConfig.notificationParams
                .combine(ServiceConfig.wifiSuspended) { params, suspended -> params to suspended }
                .combine(screenEvents) {
                    state, screenOn -> Triple(state.first, state.second, screenOn)
                }.combine(ServiceConfig.notificationRefresh) { state, _ -> state }
                .collectLatest { (params, suspended, screenOn) ->
                    if (suspended) {
                        update(params.extended(idleSpeedText, true))
                        return@collectLatest
                    }
                    if (!screenOn || !notificationsEnabled()) {
                        update(params.extended(idleSpeedText, false))
                        return@collectLatest
                    }
                    ServiceConfig.notificationParams.map { it.onlyStatisticsProxy }
                        .distinctUntilChanged()
                        .flatMapLatest(::speedTexts)
                        .combine(ServiceConfig.notificationParams) { speedText, current ->
                            current.extended(speedText, false)
                        }
                        .distinctUntilChanged()
                        .collect(::update)
                }
        }
    }

    private fun isScreenOn() =
        service.getSystemService<PowerManager>()?.isInteractive ?: true

    private fun notificationsEnabled(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.N) return true
        return service.getSystemService<NotificationManager>()?.areNotificationsEnabled() ?: true
    }

    private val notificationBuilder = service.createNotificationBuilder()

    private var lastParams: ExtendedNotificationParams? = null
    private var retry: Job? = null
    private var lastActions: Pair<Boolean, String>? = null

    private fun update(params: ExtendedNotificationParams) {
        lastParams = params
        val posted = runCatching {
            val actions = params.showStopAction to params.stopText
            val rebuild = lastActions != actions
            service.startForeground(buildServiceNotification(notificationBuilder, params, rebuild))
            if (rebuild) lastActions = actions
        }.isSuccess
        if (!posted && retry == null) {
            retry = scope.launch {
                delay(1_000)
                retry = null
                lastParams?.let(::update)
            }
        }
    }

    @Suppress("DEPRECATION")
    override fun stop() {
        retry?.cancel()
        retry = null
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            service.stopForeground(STOP_FOREGROUND_REMOVE)
        } else {
            service.stopForeground(true)
        }
    }
}
