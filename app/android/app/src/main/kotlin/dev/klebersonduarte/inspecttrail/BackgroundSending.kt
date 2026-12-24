package dev.klebersonduarte.inspecttrail

import android.content.Context
import androidx.work.BackoffPolicy
import androidx.work.Constraints
import androidx.work.CoroutineWorker
import androidx.work.ExistingWorkPolicy
import androidx.work.NetworkType
import androidx.work.OneTimeWorkRequestBuilder
import androidx.work.WorkManager
import androidx.work.WorkerParameters
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlinx.coroutines.withTimeoutOrNull
import java.util.concurrent.TimeUnit

/** Sends what is waiting as soon as there is a connection, also with the application closed. */
class SendWorker(context: Context, parameters: WorkerParameters) : CoroutineWorker(context, parameters) {
    override suspend fun doWork(): Result = withContext(Dispatchers.Main) {
        val nothingLeft = withTimeoutOrNull(LONGEST_MILLIS) { BackgroundSending.send(applicationContext) }
        if (nothingLeft == true) Result.success() else Result.retry()
    }

    private companion object {
        const val LONGEST_MILLIS = 8 * 60 * 1000L
    }
}

/** Only used on the main thread, so the application and the worker never send at the same time. */
object BackgroundSending {
    private const val CHANNEL = "dev.klebersonduarte.inspecttrail/background"
    private const val WORK = "send-inspections"

    private var application: Pair<BinaryMessenger, MethodChannel>? = null
    private var asking: Pair<BinaryMessenger, CompletableDeferred<Boolean>>? = null
    private var unattended: UnattendedEngine? = null

    fun attach(context: Context, messenger: BinaryMessenger) {
        unattended?.stop()
        val channel = MethodChannel(messenger, CHANNEL)
        channel.setMethodCallHandler { call, result ->
            if (call.method == "schedule") {
                schedule(context)
                result.success(null)
            } else {
                result.notImplemented()
            }
        }
        application = messenger to channel
    }

    fun detach(messenger: BinaryMessenger) {
        if (application?.first === messenger) application = null
        asking?.takeIf { it.first === messenger }?.second?.complete(false)
    }

    suspend fun send(context: Context): Boolean {
        application?.let { (messenger, channel) -> return ask(messenger, channel) }
        val engine = UnattendedEngine(context, CHANNEL)
        unattended = engine
        try {
            return engine.nothingLeft.await()
        } finally {
            engine.stop()
            if (unattended === engine) unattended = null
        }
    }

    private fun schedule(context: Context) {
        val request = OneTimeWorkRequestBuilder<SendWorker>()
            .setConstraints(Constraints.Builder().setRequiredNetworkType(NetworkType.CONNECTED).build())
            .setBackoffCriteria(BackoffPolicy.EXPONENTIAL, 30, TimeUnit.SECONDS)
            .build()
        WorkManager.getInstance(context).enqueueUniqueWork(WORK, ExistingWorkPolicy.KEEP, request)
    }

    private suspend fun ask(messenger: BinaryMessenger, channel: MethodChannel): Boolean {
        val answer = CompletableDeferred<Boolean>()
        asking = messenger to answer
        channel.invokeMethod("send", null, object : MethodChannel.Result {
            override fun success(result: Any?) {
                answer.complete(result == true)
            }

            override fun error(code: String, message: String?, details: Any?) {
                answer.complete(false)
            }

            override fun notImplemented() {
                answer.complete(false)
            }
        })
        try {
            return answer.await()
        } finally {
            if (asking?.second === answer) asking = null
        }
    }
}

private class UnattendedEngine(context: Context, channel: String) {
    val nothingLeft = CompletableDeferred<Boolean>()
    private val engine = FlutterEngine(context)
    private var stopped = false

    init {
        val messenger = engine.dartExecutor.binaryMessenger
        DeviceKey.register(messenger)
        MethodChannel(messenger, channel).setMethodCallHandler { call, result ->
            result.success(null)
            if (call.method == "finished") nothingLeft.complete(call.arguments == true)
        }
        engine.dartExecutor.executeDartEntrypoint(
            DartExecutor.DartEntrypoint(
                FlutterInjector.instance().flutterLoader().findAppBundlePath(),
                "sendInBackground",
            )
        )
    }

    fun stop() {
        if (stopped) return
        stopped = true
        nothingLeft.complete(false)
        engine.destroy()
    }
}
