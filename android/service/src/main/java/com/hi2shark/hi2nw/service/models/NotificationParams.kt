package com.hi2shark.hi2nw.service.models

data class NotificationParams(
    val title: String = "HI2NW",
    val stopText: String = "STOP",
    val suspendedText: String = "Suspended…",
    val onlyStatisticsProxy: Boolean = false,
    val showStopAction: Boolean = true,
)
