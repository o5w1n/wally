package com.wally.wally_mobile.sms

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.provider.Telephony
import androidx.core.content.ContextCompat
import androidx.work.CoroutineWorker
import androidx.work.ExistingPeriodicWorkPolicy
import androidx.work.PeriodicWorkRequestBuilder
import androidx.work.WorkManager
import androidx.work.WorkerParameters
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.io.IOException
import java.util.concurrent.TimeUnit

/**
 * Daily background catch-up worker. When READ_SMS is held, reads allowlisted inbox SMS newer
 * than [KEY_LAST_WORKER_SCAN_MS] and appends them to [PendingSmsQueue] with zero parsing or SMS logging.
 */
class CatchUpWorker(
    appContext: Context,
    params: WorkerParameters,
) : CoroutineWorker(appContext, params) {

    override suspend fun doWork(): Result = withContext(Dispatchers.IO) {
        if (ContextCompat.checkSelfPermission(applicationContext, Manifest.permission.READ_SMS) !=
            PackageManager.PERMISSION_GRANTED
        ) {
            return@withContext Result.success()
        }

        val scanStartedAt = System.currentTimeMillis()
        val prefs = applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val sinceUtcMs = if (prefs.contains(KEY_LAST_WORKER_SCAN_MS)) {
            prefs.getLong(KEY_LAST_WORKER_SCAN_MS, 0L)
        } else {
            maxOf(0L, scanStartedAt - ONE_DAY_MS)
        }

        return@withContext try {
            val spec = SmsCursorStore.buildQueryArgs(SenderAllowlist.DEFAULT_SENDERS, sinceUtcMs)
            val entries = mutableListOf<PendingSmsEntry>()
            val cursor = applicationContext.contentResolver.query(
                Telephony.Sms.Inbox.CONTENT_URI,
                SmsCursorStore.PROJECTION,
                spec.selection,
                spec.selectionArgs,
                spec.sortOrder,
            ) ?: return@withContext Result.retry()

            cursor.use { rawCursor ->
                val rowCursor = AndroidSmsRowCursor(rawCursor)
                while (rowCursor.moveToNext()) {
                    val row = rowCursor.currentRow()
                    if (row.body.isNotBlank()) {
                        entries.add(
                            PendingSmsEntry(
                                address = row.address,
                                body = row.body,
                                receivedAt = row.date,
                            ),
                        )
                    }
                }
            }

            if (entries.isNotEmpty()) {
                PendingSmsQueue(PendingSmsQueue.defaultFile(applicationContext)).enqueueAll(entries)
            }
            prefs.edit().putLong(KEY_LAST_WORKER_SCAN_MS, scanStartedAt).apply()
            Result.success()
        } catch (_: SecurityException) {
            Result.success()
        } catch (_: IOException) {
            Result.retry()
        }
    }

    companion object {
        const val UNIQUE_WORK_NAME = "wally_daily_sms_catch_up"
        private const val PREFS_NAME = "wally_sms_catch_up"
        private const val KEY_LAST_WORKER_SCAN_MS = "last_worker_scan_ms"
        private const val ONE_DAY_MS = 24L * 60L * 60L * 1000L

        fun schedule(context: Context) {
            val appContext = context.applicationContext ?: context
            val prefs = appContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            if (!prefs.contains(KEY_LAST_WORKER_SCAN_MS)) {
                prefs.edit().putLong(KEY_LAST_WORKER_SCAN_MS, System.currentTimeMillis()).apply()
            }
            val request = PeriodicWorkRequestBuilder<CatchUpWorker>(24, TimeUnit.HOURS).build()
            WorkManager.getInstance(appContext).enqueueUniquePeriodicWork(
                UNIQUE_WORK_NAME,
                ExistingPeriodicWorkPolicy.KEEP,
                request,
            )
        }
    }
}
