package com.hi2shark.hi2nw.service

import com.hi2shark.hi2nw.service.models.NotificationParams
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.asStateFlow

object ServiceConfig {
    private val mutableNotificationParams = MutableStateFlow(NotificationParams())
    private val mutableMitm = MutableStateFlow(false)
    private val mutableSuspendOnWifiSsids = MutableStateFlow<Set<String>>(emptySet())
    private val mutableWifiSuspended = MutableStateFlow(false)
    private val mutableWifiWatchState = MutableStateFlow("{}")
    private val mutableNotificationRefresh = MutableStateFlow(0L)

    val notificationParams = mutableNotificationParams.asStateFlow()

    val mitm = mutableMitm.asStateFlow()

    val suspendOnWifiSsids = mutableSuspendOnWifiSsids.asStateFlow()

    val wifiSuspended = mutableWifiSuspended.asStateFlow()

    val wifiWatchState = mutableWifiWatchState.asStateFlow()

    val notificationRefresh = mutableNotificationRefresh.asStateFlow()

    fun updateNotificationParams(params: NotificationParams) {
        mutableNotificationParams.value = params
    }

    fun updateMitm(enabled: Boolean) {
        mutableMitm.value = enabled
    }

    fun updateSuspendOnWifiSsids(value: Set<String>) {
        mutableSuspendOnWifiSsids.value = value
    }

    fun updateWifiSuspended(value: Boolean) {
        mutableWifiSuspended.value = value
    }

    fun updateWifiWatchState(value: String) {
        mutableWifiWatchState.value = value
    }

    fun requestNotificationRefresh() {
        mutableNotificationRefresh.value++
    }
}
