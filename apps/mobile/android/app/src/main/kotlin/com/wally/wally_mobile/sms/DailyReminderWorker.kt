package com.wally.wally_mobile.sms

import android.content.Context
import android.util.Log
import androidx.work.CoroutineWorker
import androidx.work.ExistingPeriodicWorkPolicy
import androidx.work.PeriodicWorkRequestBuilder
import androidx.work.WorkManager
import androidx.work.WorkerParameters
import com.wally.wally_mobile.MainActivity
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlinx.coroutines.withTimeoutOrNull
import java.util.concurrent.TimeUnit

/** Asks Dart what today's reminder says, posts it, and books tomorrow's run (§6.6). */
class DailyReminderWorker(
    appContext: Context,
    params: WorkerParameters,
) : CoroutineWorker(appContext, params) {

    override suspend fun doWork(): Result {
        val store = DailyReminderStore(applicationContext)
        if (stillApplies(store)) {
            val content = loadContent()
            // Asked again: the app may have been opened while Dart was counting.
            if (content != null &&
                stillApplies(store) &&
                DailyReminderNotifier.post(applicationContext, content)
            ) {
                store.markPosted(System.currentTimeMillis())
            }
        }
        // A failed day is skipped, not retried: a retry's backoff would fight the next run's time.
        store.minuteOfDay?.let { enqueue(applicationContext, it) }
        return Result.success()
    }

    private fun stillApplies(store: DailyReminderStore): Boolean =
        store.shouldPost(System.currentTimeMillis(), MainActivity.isVisible)

    private suspend fun loadContent(): DailyReminderContent? = withContext(Dispatchers.Main) {
        val completion = CompletableDeferred<DailyReminderContent?>()
        var engine: FlutterEngine? = null
        var plugin: SmsBridgePlugin? = null
        try {
            val loader = FlutterInjector.instance().flutterLoader()
            loader.startInitialization(applicationContext)
            loader.ensureInitializationComplete(applicationContext, null)

            val createdEngine = FlutterEngine(applicationContext)
            engine = createdEngine
            plugin = SmsBridgePlugin(
                appContext = applicationContext,
                messenger = createdEngine.dartExecutor.binaryMessenger,
                activity = null,
                onDailyReminderComplete = { completion.complete(it) },
            )
            createdEngine.dartExecutor.executeDartEntrypoint(
                DartExecutor.DartEntrypoint(
                    loader.findAppBundlePath(),
                    DART_ENTRYPOINT_LIBRARY,
                    DART_ENTRYPOINT_NAME,
                ),
            )
            withTimeoutOrNull(LOAD_TIMEOUT_MS) { completion.await() }
        } catch (e: CancellationException) {
            throw e
        } catch (e: Exception) {
            Log.w(TAG, "Headless daily reminder failed (${e::class.java.simpleName})")
            null
        } finally {
            plugin?.dispose()
            engine?.destroy()
        }
    }

    companion object {
        private const val UNIQUE_WORK_NAME = "wally_daily_reminder"
        private const val DART_ENTRYPOINT_LIBRARY =
            "package:wally_mobile/ingest/daily_reminder_entrypoint.dart"
        private const val DART_ENTRYPOINT_NAME = "dailyReminderEntrypoint"
        private const val LOAD_TIMEOUT_MS = 20_000L
        private const val TAG = "WallyDailyReminder"

        /** Books the reminder at [minuteOfDay], or turns it off when null. Safe to repeat. */
        fun set(context: Context, minuteOfDay: Int?) {
            DailyReminderStore(context).minuteOfDay = minuteOfDay
            if (minuteOfDay == null) {
                WorkManager.getInstance(context).cancelUniqueWork(UNIQUE_WORK_NAME)
                DailyReminderNotifier.cancel(context)
            } else {
                enqueue(context, minuteOfDay)
            }
        }

        private fun enqueue(context: Context, minuteOfDay: Int) {
            val request = PeriodicWorkRequestBuilder<DailyReminderWorker>(24, TimeUnit.HOURS)
                .setNextScheduleTimeOverride(
                    DailyReminderRules.nextRunAt(System.currentTimeMillis(), minuteOfDay),
                )
                .build()
            // UPDATE leaves a running worker alone, so the worker can book its own next run.
            WorkManager.getInstance(context).enqueueUniquePeriodicWork(
                UNIQUE_WORK_NAME,
                ExistingPeriodicWorkPolicy.UPDATE,
                request,
            )
        }
    }
}
