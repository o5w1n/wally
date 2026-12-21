package com.wally.wally_mobile.sms

import android.content.Context
import android.util.Log
import androidx.work.CoroutineWorker
import androidx.work.Data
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
 * Expedited worker that spins up a headless FlutterEngine to execute notification category
 * sort and Undo actions through Dart's SortService (NFR-OP-04, FR-12b, §6.3.1).
 */
class NotificationSortWorker(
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
        val payload = buildPayload(inputData) ?: return Result.success()
        val completion = CompletableDeferred<Triple<Boolean, Boolean, String?>>()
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
                    pendingNotificationAction = payload,
                    onNotificationActionComplete = { success, dbChanged, txnId ->
                        if (!completion.isCompleted) {
                            completion.complete(Triple(success, dbChanged, txnId))
                        }
                    },
                )

                val entrypoint = DartExecutor.DartEntrypoint(
                    loader.findAppBundlePath(),
                    DART_ENTRYPOINT_LIBRARY,
                    DART_ENTRYPOINT_NAME,
                )
                createdEngine.dartExecutor.executeDartEntrypoint(entrypoint)

                val outcome = withTimeoutOrNull(ACTION_TIMEOUT_MS) {
                    completion.await()
                }
                if (outcome == null) {
                    Log.w(TAG, "Headless notification action timed out")
                    return@withContext Result.retry()
                }
                val (success, dbChanged, txnId) = outcome
                if (dbChanged) {
                    SmsBridgePlugin.notifyExternalDatabaseChange(txnId)
                }
                if (success) Result.success() else Result.retry()
            } catch (e: Exception) {
                Log.w(TAG, "Headless notification action failed (${e::class.java.simpleName})")
                Result.retry()
            } finally {
                plugin?.dispose()
                engine?.destroy()
            }
        }
    }

    private fun buildPayload(data: Data): Map<String, Any?>? {
        val type = data.getString(KEY_ACTION_TYPE) ?: return null
        val txnId = data.getString(KEY_TXN_ID)?.takeIf { it.isNotBlank() } ?: return null
        return when (type) {
            ACTION_TYPE_SORT -> {
                val categoryId = data.getString(KEY_CATEGORY_ID)?.takeIf { it.isNotBlank() }
                    ?: return null
                mapOf(
                    "type" to ACTION_TYPE_SORT,
                    "txnId" to txnId,
                    "categoryId" to categoryId,
                )
            }

            ACTION_TYPE_UNDO -> {
                val priorCategoryId =
                    data.getString(KEY_PRIOR_CATEGORY_ID)?.takeIf { it.isNotBlank() }
                        ?: return null
                val hasPriorEditedAt = data.getBoolean(KEY_HAS_PRIOR_EDITED_AT, false)
                val priorEditedAt = if (hasPriorEditedAt) {
                    data.getLong(KEY_PRIOR_EDITED_AT, 0L)
                } else {
                    null
                }
                mapOf(
                    "type" to ACTION_TYPE_UNDO,
                    "txnId" to txnId,
                    "priorCategoryId" to priorCategoryId,
                    "priorUserEdited" to data.getBoolean(KEY_PRIOR_USER_EDITED, false),
                    "priorEditedAt" to priorEditedAt,
                    "priorUpdatedAt" to data.getLong(KEY_PRIOR_UPDATED_AT, 0L),
                    "expectedUpdatedAt" to data.getLong(KEY_EXPECTED_UPDATED_AT, 0L),
                )
            }

            else -> null
        }
    }

    companion object {
        const val UNIQUE_WORK_NAME = "wally_notification_sort"
        const val ACTION_TYPE_SORT = "sort"
        const val ACTION_TYPE_UNDO = "undo"

        const val KEY_ACTION_TYPE = "action_type"
        const val KEY_TXN_ID = "txn_id"
        const val KEY_CATEGORY_ID = "category_id"
        const val KEY_PRIOR_CATEGORY_ID = "prior_category_id"
        const val KEY_PRIOR_USER_EDITED = "prior_user_edited"
        const val KEY_HAS_PRIOR_EDITED_AT = "has_prior_edited_at"
        const val KEY_PRIOR_EDITED_AT = "prior_edited_at"
        const val KEY_PRIOR_UPDATED_AT = "prior_updated_at"
        const val KEY_EXPECTED_UPDATED_AT = "expected_updated_at"
        const val NO_EDITED_AT_SENTINEL = -1L

        private const val DART_ENTRYPOINT_LIBRARY =
            "package:wally_mobile/ingest/notification_sort_entrypoint.dart"
        private const val DART_ENTRYPOINT_NAME = "notificationSortEntrypoint"
        private const val ACTION_TIMEOUT_MS = 20_000L
        private const val FOREGROUND_NOTIFICATION_ID = 4202
        private const val TAG = "WallyNotifSortWorker"

        fun enqueue(context: Context, data: Data) {
            val appContext = context.applicationContext ?: context
            val request = OneTimeWorkRequestBuilder<NotificationSortWorker>()
                .setInputData(data)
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
