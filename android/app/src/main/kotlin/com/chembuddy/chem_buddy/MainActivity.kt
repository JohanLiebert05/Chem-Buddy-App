package com.chembuddy.chem_buddy

import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        requestHighestRefreshRate()
    }

    override fun onResume() {
        super.onResume()
        requestHighestRefreshRate()
    }

    private fun requestHighestRefreshRate() {
        // Keep the current resolution; a resolution switch can blank the display.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            try {
                val activeDisplay = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                    display ?: windowManager.defaultDisplay
                } else {
                    @Suppress("DEPRECATION")
                    windowManager.defaultDisplay
                } ?: return
                val current = activeDisplay.mode
                val modes = activeDisplay.supportedModes
                var maxRate = current.refreshRate
                var targetModeId = current.modeId
                for (mode in modes) {
                    if (mode.physicalWidth == current.physicalWidth &&
                        mode.physicalHeight == current.physicalHeight &&
                        mode.refreshRate > maxRate) {
                        maxRate = mode.refreshRate
                        targetModeId = mode.modeId
                    }
                }
                val params = window.attributes
                var changed = false
                if (params.preferredDisplayModeId != targetModeId) {
                    params.preferredDisplayModeId = targetModeId
                    changed = true
                }
                if (params.preferredRefreshRate != maxRate) {
                    params.preferredRefreshRate = maxRate
                    changed = true
                }
                if (changed) {
                    window.attributes = params
                }
            } catch (_: Exception) {
                // Graceful fallback
            }
        }
    }
}
