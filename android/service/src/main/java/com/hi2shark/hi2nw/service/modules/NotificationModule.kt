package com.hi2shark.hi2nw.service.modules

import android.app.Notification
import android.app.Notification.FOREGROUND_SERVICE_IMMEDIATE
import android.app.NotificationManager
import android.app.Service
import android.app.Service.STOP_FOREGROUND_REMOVE
import android.content.Intent
import android.os.Build
import android.os.PowerManager
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.getSystemService
import com.hi2shark.hi2nw.common.Components
import com.hi2shark.hi2nw.common.GlobalState
import com.hi2shark.hi2nw.common.QuickAction
import com.hi2shark.hi2nw.common.ensureNotificationChannel
import com.hi2shark.hi2nw.common.quickIntent
import com.hi2shark.hi2nw.common.receiveBroadcastFlow
import com.hi2shark.hi2nw.common.startForeground
import com.hi2shark.hi2nw.common.toPendingIntent
import com.hi2shark.hi2nw.core.Core
import com.hi2shark.hi2nw.service.R
import com.hi2shark.hi2nw.service.ServiceConfig
import com.hi2shark.hi2nw.service.SpeedTextReader
import com.hi2shark.hi2nw.service.models.NotificationParams
import com.hi2shark.hi2nw.service.models.getSpeedTrafficText
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.collectLatest
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.drop
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.flow.mapNotNull
import kotlinx.coroutines.flow.merge
import kotlinx.coroutines.flow.scan
import kotlinx.coroutines.launch

internal const val NOTIFICATION_TICK_INTERVAL_MS = 1_000L

internal enum class NotificationTrigger {
    ScreenOn,
    ScreenOff,
    UserPresent,
    PermissionChanged,
    ForegroundRefresh,
}

internal data class ExtendedNotificationParams(
    val title: String,
    val stopText: String,
    val showStopAction: Boolean,
    val contentText: String,
    val suspendedText: String,
)

internal data class NotificationRender(
    val params: ExtendedNotificationParams,
    val whenMillis: Long,
)

private data class NotificationWakeState(
    val screenOn: Boolean,
    val notificationsEnabled: Boolean,
    val repostGeneration: Long,
)

private data class NotificationInput(
    val wake: NotificationWakeState,
    val params: NotificationParams,
    val suspended: Boolean,
)

internal fun NotificationParams.toExtended(
    suspended: Boolean = ServiceConfig.runtimeState.isSuspended,
    readSpeed: (Boolean) -> String = Core::getSpeedTrafficText,
): ExtendedNotificationParams = ExtendedNotificationParams(
    title,
    stopText,
    showStopAction,
    if (suspended) {
        suspendedText
    } else {
        runCatching { readSpeed(onlyStatisticsProxy) }.getOrDefault("")
    },
    suspendedText,
)

internal fun Service.promoteToInitialForeground() {
    ensureNotificationChannel()
    startForeground(buildServiceNotification(this, ServiceConfig.notificationParams.value.toExtended()))
}

@Suppress("DEPRECATION")
internal fun Service.stopForegroundCompat() {
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
        stopForeground(STOP_FOREGROUND_REMOVE)
    } else {
        stopForeground(true)
    }
}

private fun buildServiceNotification(
    service: Service,
    params: ExtendedNotificationParams,
    builder: NotificationCompat.Builder = createNotificationBuilder(service),
    stopPendingIntent: android.app.PendingIntent = QuickAction.STOP.quickIntent.toPendingIntent,
    updateActions: Boolean = true,
    whenMillis: Long? = null,
): Notification = with(builder) {
    setContentTitle(params.title)
    setContentText(params.contentText)
    if (whenMillis != null) {
        setWhen(whenMillis)
    }
    if (updateActions) {
        clearActions()
        if (params.showStopAction) {
            addAction(0, params.stopText, stopPendingIntent)
        }
    }
    build()
}

private fun createNotificationBuilder(service: Service): NotificationCompat.Builder {
    val intent = Intent().setComponent(Components.mainActivity)
    return NotificationCompat.Builder(
        service,
        GlobalState.NOTIFICATION_CHANNEL,
    ).apply {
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

private fun safeRead(default: Boolean, block: () -> Boolean): Boolean =
    runCatching(block).getOrDefault(default)

internal suspend fun collectNotificationUpdates(
    triggers: Flow<NotificationTrigger>,
    paramsFlow: Flow<NotificationParams>,
    suspendedFlow: Flow<Boolean>,
    initialParams: NotificationParams,
    initialSuspended: Boolean,
    initialPosted: ExtendedNotificationParams,
    initialWhenMillis: Long,
    isScreenOn: () -> Boolean,
    areNotificationsEnabled: () -> Boolean,
    readSpeed: (Boolean) -> String,
    resetSpeed: () -> Unit,
    nowMillis: () -> Long,
    tickIntervalMillis: Long = NOTIFICATION_TICK_INTERVAL_MS,
    onUpdate: (NotificationRender) -> Boolean,
) {
    var lastState = initialParams to initialSuspended
    var lastSuspended = initialSuspended
    var lastOnlyStatisticsProxy = initialParams.onlyStatisticsProxy
    var lastRepostGeneration = 0L
    var lastPosted: ExtendedNotificationParams? = initialPosted
    var stateChangedAt = initialWhenMillis

    fun post(params: NotificationParams, suspended: Boolean, force: Boolean) {
        val next = params.toExtended(suspended = suspended, readSpeed = readSpeed)
        if (!force && next == lastPosted) return
        if (onUpdate(NotificationRender(params = next, whenMillis = stateChangedAt))) {
            lastPosted = next
        } else {
            lastPosted = null
        }
    }

    val initialWake = NotificationWakeState(
        screenOn = safeRead(default = true, isScreenOn),
        notificationsEnabled = safeRead(default = true, areNotificationsEnabled),
        repostGeneration = 0L,
    )
    val wakeFlow = triggers.scan(initialWake) { current, trigger ->
        val enabled = safeRead(default = true, areNotificationsEnabled)
        when (trigger) {
            NotificationTrigger.ScreenOff -> NotificationWakeState(
                screenOn = false,
                notificationsEnabled = enabled,
                repostGeneration = current.repostGeneration,
            )

            NotificationTrigger.ScreenOn -> NotificationWakeState(
                screenOn = true,
                notificationsEnabled = enabled,
                repostGeneration = if (enabled) current.repostGeneration + 1 else current.repostGeneration,
            )

            NotificationTrigger.UserPresent,
            NotificationTrigger.PermissionChanged,
            NotificationTrigger.ForegroundRefresh,
            -> NotificationWakeState(
                screenOn = safeRead(default = true, isScreenOn),
                notificationsEnabled = enabled,
                repostGeneration = if (enabled) current.repostGeneration + 1 else current.repostGeneration,
            )
        }
    }

    combine(wakeFlow, paramsFlow, suspendedFlow, ::NotificationInput).collectLatest { input ->
        if (!input.wake.notificationsEnabled) return@collectLatest
        val nextState = input.params to input.suspended
        val stateChanged = nextState != lastState
        val forceRepost = input.wake.repostGeneration != lastRepostGeneration
        if (!input.wake.screenOn && !stateChanged && !forceRepost) return@collectLatest

        if (input.suspended != lastSuspended) {
            stateChangedAt = nowMillis()
            resetSpeed()
            lastSuspended = input.suspended
        }
        if (input.params.onlyStatisticsProxy != lastOnlyStatisticsProxy) {
            resetSpeed()
            lastOnlyStatisticsProxy = input.params.onlyStatisticsProxy
        }
        lastState = nextState
        lastRepostGeneration = input.wake.repostGeneration

        if (stateChanged || forceRepost) {
            post(input.params, input.suspended, force = true)
        }
        if (!input.wake.screenOn || input.suspended) return@collectLatest

        while (true) {
            delay(tickIntervalMillis)
            post(input.params, input.suspended, force = false)
        }
    }
}

internal class NotificationModule(
    private val service: Service,
    private val scope: CoroutineScope,
) : ServiceModule {
    private val speedTexts = SpeedTextReader()
    private var lastActionState: Pair<Boolean, String>? = null

    override fun start() {
        service.ensureNotificationChannel()
        val startedAt = System.currentTimeMillis()
        val initialSuspended = ServiceConfig.runtimeState.isSuspended
        val initialParams = ServiceConfig.notificationParams.value
        val initial = initialParams.toExtended(
            suspended = initialSuspended,
            readSpeed = speedTexts::read,
        )
        lastActionState = initial.showStopAction to initial.stopText
        service.startForeground(
            buildServiceNotification(
                service = service,
                params = initial,
                builder = notificationBuilder,
                stopPendingIntent = stopIntent,
                whenMillis = startedAt,
            ),
        )
        scope.launch {
            // Some ROMs drop updates posted behind the keyguard, so USER_PRESENT
            // and foreground resume force a repost; USER_PRESENT comes from SystemUI
            // and requires an exported receiver.
            val broadcastTriggers = service.receiveBroadcastFlow(exported = true) {
                addAction(Intent.ACTION_SCREEN_ON)
                addAction(Intent.ACTION_SCREEN_OFF)
                addAction(Intent.ACTION_USER_PRESENT)
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                    addAction(NotificationManager.ACTION_APP_BLOCK_STATE_CHANGED)
                }
            }.mapNotNull { intent ->
                when (intent.action) {
                    Intent.ACTION_SCREEN_ON -> NotificationTrigger.ScreenOn
                    Intent.ACTION_SCREEN_OFF -> NotificationTrigger.ScreenOff
                    Intent.ACTION_USER_PRESENT -> NotificationTrigger.UserPresent
                    else -> if (
                        Build.VERSION.SDK_INT >= Build.VERSION_CODES.P &&
                        intent.action == NotificationManager.ACTION_APP_BLOCK_STATE_CHANGED
                    ) {
                        NotificationTrigger.PermissionChanged
                    } else {
                        null
                    }
                }
            }
            val refreshTriggers = ServiceConfig.notificationRefreshEpoch
                .drop(1)
                .map { NotificationTrigger.ForegroundRefresh }

            collectNotificationUpdates(
                triggers = merge(broadcastTriggers, refreshTriggers),
                paramsFlow = ServiceConfig.notificationParams,
                suspendedFlow = ServiceConfig.runtimeState.isSuspendedFlow,
                initialParams = initialParams,
                initialSuspended = initialSuspended,
                initialPosted = initial,
                initialWhenMillis = startedAt,
                isScreenOn = ::isScreenOn,
                areNotificationsEnabled = ::areNotificationsEnabled,
                readSpeed = speedTexts::read,
                resetSpeed = speedTexts::reset,
                nowMillis = System::currentTimeMillis,
                onUpdate = ::update,
            )
        }
    }

    private fun isScreenOn() =
        service.getSystemService<PowerManager>()?.isInteractive ?: true

    private fun areNotificationsEnabled() =
        NotificationManagerCompat.from(service).areNotificationsEnabled()

    private val notificationBuilder: NotificationCompat.Builder by lazy {
        createNotificationBuilder(service)
    }

    private val stopIntent by lazy { QuickAction.STOP.quickIntent.toPendingIntent }

    private fun update(render: NotificationRender): Boolean = runCatching {
        val manager = service.getSystemService<NotificationManager>() ?: return@runCatching false
        val params = render.params
        val actionState = params.showStopAction to params.stopText
        val actionsChanged = actionState != lastActionState
        val notification = buildServiceNotification(
            service = service,
            params = params,
            builder = notificationBuilder,
            stopPendingIntent = stopIntent,
            updateActions = actionsChanged,
            whenMillis = render.whenMillis,
        )
        lastActionState = actionState
        manager.notify(GlobalState.NOTIFICATION_ID, notification)
        true
    }.onFailure { error ->
        GlobalState.log("Unable to update notification: $error")
    }.getOrDefault(false)

    override fun stop() {
        service.stopForegroundCompat()
    }
}
