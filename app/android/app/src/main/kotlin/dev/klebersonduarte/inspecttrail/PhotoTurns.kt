package dev.klebersonduarte.inspecttrail

import android.app.Activity
import android.view.OrientationEventListener
import io.flutter.plugin.common.EventChannel

/**
 * Tells how many quarter turns to the right bring a photo upright. The camera follows the screen,
 * which stays still when the technician turns only the phone.
 */
class PhotoTurns(private val activity: Activity) : EventChannel.StreamHandler {
    private var listener: OrientationEventListener? = null

    override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
        listener?.disable()
        listener = object : OrientationEventListener(activity) {
            private var last = -1

            override fun onOrientationChanged(degrees: Int) {
                if (degrees == ORIENTATION_UNKNOWN) return
                val turns = ((degrees + 45) / 90 + screenRotation()) % 4
                if (turns == last) return
                last = turns
                events.success(turns)
            }
        }.apply { enable() }
    }

    override fun onCancel(arguments: Any?) {
        listener?.disable()
        listener = null
    }

    @Suppress("DEPRECATION")
    private fun screenRotation() = activity.windowManager.defaultDisplay.rotation

    companion object {
        const val CHANNEL = "dev.klebersonduarte.inspecttrail/photo_turns"
    }
}
