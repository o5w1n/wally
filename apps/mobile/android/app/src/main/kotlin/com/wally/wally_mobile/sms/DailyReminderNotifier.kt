package com.wally.wally_mobile.sms

import android.Manifest
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import com.wally.wally_mobile.MainActivity
import com.wally.wally_mobile.R

/**
 * Posts the daily reminder (§6.6). Its text never carries a name or an amount, so it is public
 * on the lock screen (NFR-SC-06).
 */
object DailyReminderNotifier {
    const val CHANNEL_ID = "daily_reminder"
    const val EXTRA_TARGET = "wally_reminder_target"
    private const val CHANNEL_NAME = "Daily reminder"
    private const val ACTION_OPEN = "com.wally.wally_mobile.ACTION_OPEN_REMINDER"
    private const val TAG = "daily_reminder"
    private const val NOTIFICATION_ID = 4203

    /** Looks at the reminder's own channel, so blocking To sort prompts doesn't count here. */
    fun isAllowed(context: Context): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            ContextCompat.checkSelfPermission(context, Manifest.permission.POST_NOTIFICATIONS) !=
            PackageManager.PERMISSION_GRANTED
        ) {
            return false
        }
        val manager = NotificationManagerCompat.from(context)
        return manager.areNotificationsEnabled() &&
            manager.getNotificationChannel(CHANNEL_ID)?.importance != NotificationManager.IMPORTANCE_NONE
    }

    /** Returns whether the reminder was posted. */
    fun post(context: Context, content: DailyReminderContent): Boolean {
        if (!isAllowed(context)) return false
        val manager = NotificationManagerCompat.from(context)
        manager.createNotificationChannel(
            NotificationChannel(CHANNEL_ID, CHANNEL_NAME, NotificationManager.IMPORTANCE_DEFAULT).apply {
                description = "One reminder a day, at the time you pick in Settings"
            },
        )
        val tapIntent = Intent(context, MainActivity::class.java).apply {
            action = ACTION_OPEN
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra(EXTRA_TARGET, content.target)
        }
        val notification = NotificationCompat.Builder(context, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_notification)
            .setContentTitle(content.title)
            .setContentIntent(
                PendingIntent.getActivity(
                    context,
                    NOTIFICATION_ID,
                    tapIntent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
                ),
            )
            .setAutoCancel(true)
            // It says "today", so it goes when the day does.
            .setTimeoutAfter(DailyReminderRules.untilMidnight(System.currentTimeMillis()))
            .setPriority(NotificationCompat.PRIORITY_DEFAULT)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .build()
        return try {
            manager.notify(TAG, NOTIFICATION_ID, notification)
            true
        } catch (_: SecurityException) {
            false
        }
    }

    fun cancel(context: Context) = NotificationManagerCompat.from(context).cancel(TAG, NOTIFICATION_ID)
}
