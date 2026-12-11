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

/**
 * Posts local notifications for newly captured unruled MoMo sends (SEQ-2, FR-12).
 * Never logs amounts or counterparty names.
 */
object ToSortNotifier {
    const val CHANNEL_ID = "wally_to_sort"
    const val CHANNEL_NAME = "To Sort reminders"
    const val ACTION_SORT_TXN = "com.wally.wally_mobile.ACTION_SORT_TXN"
    const val EXTRA_SORT_TXN_ID = "wally_sort_txn_id"

    fun buildToSortPrompt(amountFormatted: String, counterpartyName: String?): String {
        val cleaned = counterpartyName?.trim()
        return if (!cleaned.isNullOrEmpty()) {
            "What was this $amountFormatted send to $cleaned for?"
        } else {
            "What was this $amountFormatted send for?"
        }
    }

    fun notify(
        context: Context,
        txnId: String,
        amountFormatted: String,
        counterpartyName: String?,
    ) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            ContextCompat.checkSelfPermission(context, Manifest.permission.POST_NOTIFICATIONS) !=
            PackageManager.PERMISSION_GRANTED
        ) {
            return
        }

        ensureChannel(context)

        val tapIntent = Intent(context, MainActivity::class.java).apply {
            action = ACTION_SORT_TXN
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra(EXTRA_SORT_TXN_ID, txnId)
        }
        val pendingIntent = PendingIntent.getActivity(
            context,
            txnId.hashCode(),
            tapIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val prompt = buildToSortPrompt(amountFormatted, counterpartyName)
        val notification = NotificationCompat.Builder(context, CHANNEL_ID)
            .setSmallIcon(context.applicationInfo.icon)
            .setContentTitle("Sort MoMo send")
            .setContentText(prompt)
            .setStyle(NotificationCompat.BigTextStyle().bigText(prompt))
            .setContentIntent(pendingIntent)
            .setAutoCancel(true)
            .setPriority(NotificationCompat.PRIORITY_DEFAULT)
            .build()

        NotificationManagerCompat.from(context).notify(txnId.hashCode(), notification)
    }

    private fun ensureChannel(context: Context) {
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
            ?: return
        if (manager.getNotificationChannel(CHANNEL_ID) != null) return
        val channel = NotificationChannel(
            CHANNEL_ID,
            CHANNEL_NAME,
            NotificationManager.IMPORTANCE_DEFAULT,
        ).apply {
            description = "Reminders to categorise new MTN MoMo transfers"
        }
        manager.createNotificationChannel(channel)
    }
}
