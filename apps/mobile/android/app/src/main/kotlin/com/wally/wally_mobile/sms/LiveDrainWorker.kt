package com.wally.wally_mobile.sms

import android.content.Context
import android.util.Log
import androidx.work.CoroutineWorker
import androidx.work.ExistingWorkPolicy
import androidx.work.ForegroundInfo
import androidx.work.OneTimeWorkRequestBuilder
import androidx.work.OutOfQuotaPolicy
import androidx.work.WorkManager
import androidx.work.WorkerParameters
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlinx.coroutines.withTimeoutOrNull

/**
 * M3 Spike: spins up a headless FlutterEngine when [PendingSmsQueue] has live SMS so Dart's
 * IngestionPipeline stores them and posts To Sort notifications while the app is closed.
 */
class LiveDrainWorker(
    appContext: Context,
    params: WorkerParameters,
) : CoroutineWorker(appContext, params) {

    override suspend fun getForegroundInfo(): ForegroundInfo {
        return ForegroundInfo(
            FOREGROUND_NOTIFICATION_ID,
            ToSortNotifier.createBackgroundNotification(applicationContext),
        )
    }

    override suspend fun doWork(): Result {
        val queue = PendingSmsQueue(PendingSmsQueue.defaultFile(applicationContext))
        val staged = queue.stageAll()
        if (staged.isEmpty()) {
            return Result.success()
        }

        val completion = CompletableDeferred<Boolean>()
        var engine: FlutterEngine? = null
        var plugin: SmsBridgePlugin? = null

        return withContext(Dispatchers.Main) {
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
                    onLiveDrainComplete = { success ->
                        if (!completion.isCompleted) {
                            completion.complete(success)
                        }
                    },
                )

                val entrypoint = DartExecutor.DartEntrypoint(
                    loader.findAppBundlePath(),
                    DART_ENTRYPOINT_LIBRARY,
                    DART_ENTRYPOINT_NAME,
                )
                createdEngine.dartExecutor.executeDartEntrypoint(entrypoint)

                val succeeded = withTimeoutOrNull(DRAIN_TIMEOUT_MS) {
                    completion.await()
                }
                if (succeeded == true) {
                    SmsBridgePlugin.notifyExternalDatabaseChange(null)
                    Result.success()
                } else {
                    Result.retry()
                }
            } catch (e: Exception) {
                Log.w(TAG, "Headless live drain failed (${e::class.java.simpleName})")
                Result.retry()
            } finally {
                plugin?.dispose()
                engine?.destroy()
            }
        }
    }

    companion object {
        const val UNIQUE_WORK_NAME = "wally_live_sms_drain"
        private const val DART_ENTRYPOINT_LIBRARY =
            "package:wally_mobile/ingest/live_drain_entrypoint.dart"
        private const val DART_ENTRYPOINT_NAME = "liveSmsDrainEntrypoint"
        private const val DRAIN_TIMEOUT_MS = 25_000L
        private const val FOREGROUND_NOTIFICATION_ID = 4201
        private const val TAG = "WallyLiveDrainWorker"

        fun enqueue(context: Context) {
            val appContext = context.applicationContext ?: context
            val request = OneTimeWorkRequestBuilder<LiveDrainWorker>()
                .setExpedited(OutOfQuotaPolicy.RUN_AS_NON_EXPEDITED_WORK_REQUEST)
                .build()
            WorkManager.getInstance(appContext).enqueueUniqueWork(
                UNIQUE_WORK_NAME,
                ExistingWorkPolicy.APPEND_OR_REPLACE,
                request,
            )
        }
    }
}
