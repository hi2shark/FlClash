package com.hi2shark.hi2nw.service

import com.hi2shark.hi2nw.core.Core
import com.hi2shark.hi2nw.service.models.VpnOptions

internal class WifiPolicy(
    private val runs: ManagedRuns,
    private val options: () -> VpnOptions?,
) {
    fun setSuspended(suspended: Boolean): Boolean = runCatching {
        if (suspended) {
            if (!Core.stopListenerResult()) false
            else if (runCatching { runs.suspend() }.getOrDefault(false)) true
            else {
                Core.startListener()
                false
            }
        } else {
            if (!Core.startListener().isSuccess) false
            else runCatching {
                runs.resume(requireNotNull(options()) { "VPN options are missing" }) { true }
            }.fold(
                onSuccess = { resumed ->
                    if (!resumed) Core.stopListenerResult()
                    resumed
                },
                onFailure = {
                    Core.stopListenerResult()
                    false
                },
            )
        }
    }.getOrDefault(false)
}
