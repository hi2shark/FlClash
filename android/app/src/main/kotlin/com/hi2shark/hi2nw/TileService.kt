package com.hi2shark.hi2nw

import android.annotation.SuppressLint
import android.os.Build
import android.service.quicksettings.Tile
import com.hi2shark.hi2nw.common.QuickAction
import com.hi2shark.hi2nw.common.quickIntent
import com.hi2shark.hi2nw.common.toPendingIntent
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch

class TileService : android.service.quicksettings.TileService() {
    private var scope: CoroutineScope? = null

    override fun onStartListening() {
        super.onStartListening()
        scope?.cancel()
        // Not Main.immediate: the state is published under the run lock, and updateTile calls the system.
        scope = CoroutineScope(SupervisorJob() + Dispatchers.Main).also { scope ->
            scope.launch {
                ServiceState.tileState.collect(::updateTile)
            }
        }
    }

    override fun onClick() {
        super.onClick()
        openQuickAction()
    }

    override fun onStopListening() {
        scope?.cancel()
        scope = null
        super.onStopListening()
    }

    private fun updateTile(tileState: TileState) {
        qsTile?.apply {
            state = when (tileState) {
                TileState.ACTIVE -> Tile.STATE_ACTIVE
                TileState.INACTIVE -> Tile.STATE_INACTIVE
                TileState.UNAVAILABLE -> Tile.STATE_UNAVAILABLE
            }
            updateTile()
        }
    }

    @SuppressLint("StartActivityAndCollapseDeprecated")
    private fun openQuickAction() {
        val intent = QuickAction.TOGGLE.quickIntent
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            startActivityAndCollapse(intent.toPendingIntent)
        } else {
            @Suppress("DEPRECATION")
            startActivityAndCollapse(intent)
        }
    }
}
