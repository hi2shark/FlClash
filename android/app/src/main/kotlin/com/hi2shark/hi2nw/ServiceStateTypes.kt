package com.hi2shark.hi2nw

import com.hi2shark.hi2nw.common.RunId
import com.hi2shark.hi2nw.common.RunIntentArbiter
import com.hi2shark.hi2nw.models.RunObservation
import com.hi2shark.hi2nw.models.SharedState
import com.hi2shark.hi2nw.service.models.VpnOptions

enum class RunState {
    STARTED,
    STARTING,
    STOPPING,
    STOPPED,
}

internal typealias RunRequest = RunIntentArbiter.Token

internal data class ServiceRuntime(
    val run: RunId,
    val options: VpnOptions,
    val startedAtMillis: Long,
    val satisfiedBy: RunRequest?,
) {
    val observation: RunObservation
        get() = RunObservation(options, startedAtMillis)
}

internal const val MISSING_CONFIG_MESSAGE = "No configuration found."
internal const val INVALID_CONFIG_MESSAGE = "Invalid configuration."
internal const val VPN_PERMISSION_MESSAGE = "VPN permission required."
internal const val START_FAILED_MESSAGE = "Failed to start service."

internal typealias OpenRun = suspend (RunRequest, VpnOptions, StartKind, SharedState?) -> Unit

internal enum class StartKind {
    START,
    RESTART,
}

internal sealed class ServiceFailure(val code: String) {
    data object VpnPermission : ServiceFailure("vpn_permission")
    data object Start : ServiceFailure("service")
    class Tun(val message: String) : ServiceFailure("tun")
}
