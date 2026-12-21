package com.hi2shark.hi2nw.service

import com.hi2shark.hi2nw.core.Core
import com.hi2shark.hi2nw.service.models.VpnOptions

internal class WifiPolicy(
    private val runs: ManagedRuns,
    private val options: () -> VpnOptions?,
    private val stopListener: () -> Boolean = Core::stopListenerResult,
    private val startListener: () -> Boolean = { Core.startListener().isSuccess },
) {
    fun setSuspended(suspended: Boolean): Boolean = runCatching {
        if (suspended) {
            if (!stopListener()) false
            else if (runCatching { runs.suspend() }.getOrDefault(false)) true
            else {
                startListener()
                false
            }
        } else {
            if (!startListener()) false
            else runCatching {
                runs.resume(requireNotNull(options()) { "VPN options are missing" }) { true }
            }.fold(
                onSuccess = { resumed ->
                    if (!resumed) stopListener()
                    resumed
                },
                onFailure = {
                    stopListener()
                    false
                },
            )
        }
    }.getOrDefault(false)
}
