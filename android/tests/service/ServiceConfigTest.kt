package com.hi2shark.hi2nw.service

import com.hi2shark.hi2nw.service.models.NotificationParams
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotSame
import org.junit.Assert.assertSame
import org.junit.Test

class ServiceConfigTest {
    @Test
    fun `notification params default to the app name and stop label`() {
        val defaults = NotificationParams()

        assertEquals("HI2NW", defaults.title)
        assertEquals("STOP", defaults.stopText)
        assertEquals(false, defaults.onlyStatisticsProxy)
        assertEquals(true, defaults.showStopAction)
    }

    @Test
    fun `updateNotificationParams emits through the state flow`() = runTest {
        val params = NotificationParams(
            title = "Profile",
            stopText = "Halt",
            onlyStatisticsProxy = true,
        )

        ServiceConfig.updateNotificationParams(params)

        assertSame(params, ServiceConfig.notificationParams.value)
    }

    @Test
    fun `notification params state flow keeps the newest value`() = runTest {
        val first = NotificationParams(title = "first")
        val second = NotificationParams(title = "second")

        ServiceConfig.updateNotificationParams(first)
        ServiceConfig.updateNotificationParams(second)

        assertSame(second, ServiceConfig.notificationParams.value)
        assertNotSame(first, ServiceConfig.notificationParams.value)
    }

    @Test
    fun `Wi-Fi policy inputs and reports flow to the service module`() {
        ServiceConfig.updateSuspendOnWifiSsids(setOf("Office", "Home"))
        ServiceConfig.updateWifiSuspended(true)
        ServiceConfig.updateWifiWatchState("""{"suspended":true}""")

        assertEquals(setOf("Office", "Home"), ServiceConfig.suspendOnWifiSsids.value)
        assertEquals(true, ServiceConfig.wifiSuspended.value)
        assertEquals("""{"suspended":true}""", ServiceConfig.wifiWatchState.value)
    }

    @Test
    fun `each notification refresh request advances the epoch`() {
        val before = ServiceConfig.notificationRefresh.value

        ServiceConfig.requestNotificationRefresh()
        ServiceConfig.requestNotificationRefresh()

        assertEquals(before + 2, ServiceConfig.notificationRefresh.value)
    }
}
