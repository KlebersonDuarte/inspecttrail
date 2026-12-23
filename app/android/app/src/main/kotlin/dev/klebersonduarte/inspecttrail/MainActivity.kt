package dev.klebersonduarte.inspecttrail

import android.app.NotificationChannel
import android.app.NotificationManager
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        createNotificationChannel()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        DeviceKey.register(messenger)
        BackgroundSending.attach(applicationContext, messenger)
        EventChannel(messenger, PhotoTurns.CHANNEL).setStreamHandler(PhotoTurns(this))
        MethodChannel(messenger, NOTIFICATIONS).setMethodCallHandler { call, result ->
            if (call.method == "clear") {
                getSystemService(NotificationManager::class.java).cancelAll()
                result.success(null)
            } else {
                result.notImplemented()
            }
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        BackgroundSending.detach(flutterEngine.dartExecutor.binaryMessenger)
        super.cleanUpFlutterEngine(flutterEngine)
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val channel = NotificationChannel(
            getString(R.string.assignments_channel),
            getString(R.string.assignments_channel_name),
            NotificationManager.IMPORTANCE_HIGH,
        )
        channel.description = getString(R.string.assignments_channel_description)
        getSystemService(NotificationManager::class.java).createNotificationChannel(channel)
    }

    private companion object {
        const val NOTIFICATIONS = "dev.klebersonduarte.inspecttrail/notifications"
    }
}
