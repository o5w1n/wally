package com.wally.wally_mobile.sms

import android.Manifest
import android.app.Notification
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
 * Posts heads-up notifications for newly captured unruled MoMo sends (SEQ-2, FR-12, FR-12b, §6.3.1).
 * Never logs amounts, counterparty names, or category labels, and never uses full-screen intent
 * or overlay permissions.
 */
object ToSortNotifier {
    const val CHANNEL_ID = "to_sort_v2"
    const val CHANNEL_NAME = "Sends to sort"
    private const val BACKGROUND_CHANNEL_ID = "wally_background_sync"
    private const val BACKGROUND_CHANNEL_NAME = "Background sync"
    private val LEGACY_CHANNEL_IDS = listOf("wally_to_sort", "to_sort")

    const val NOTIFICATION_TITLE = "What was this for?"
    const val PUBLIC_NOTIFICATION_TEXT = "A MoMo send to sort"
    const val CONFIRMATION_TIMEOUT_MS = 10_000L

    const val ACTION_SORT_TXN = "com.wally.wally_mobile.ACTION_SORT_TXN"
    const val ACTION_SORT_CATEGORY = "com.wally.wally_mobile.ACTION_SORT_CATEGORY"
    const val ACTION_UNDO_SORT = "com.wally.wally_mobile.ACTION_UNDO_SORT"

    const val EXTRA_SORT_TXN_ID = "wally_sort_txn_id"
    const val EXTRA_CATEGORY_ID = "wally_category_id"
    const val EXTRA_CATEGORY_NAME = "wally_category_name"
    const val EXTRA_PRIOR_CATEGORY_ID = "wally_prior_category_id"
    const val EXTRA_PRIOR_USER_EDITED = "wally_prior_user_edited"
    const val EXTRA_HAS_PRIOR_EDITED_AT = "wally_has_prior_edited_at"
    const val EXTRA_PRIOR_EDITED_AT = "wally_prior_edited_at"
    const val EXTRA_PRIOR_UPDATED_AT = "wally_prior_updated_at"
    const val EXTRA_EXPECTED_UPDATED_AT = "wally_expected_updated_at"

    data class CategoryAction(val id: String, val name: String)

    data class UndoSnapshot(
        val txnId: String,
        val priorCategoryId: String,
        val priorUserEdited: Boolean,
        val priorEditedAt: Long?,
        val priorUpdatedAt: Long,
        val expectedUpdatedAt: Long,
    )

    fun buildToSortText(
        amountFormatted: String,
        counterpartyName: String?,
        hideAmounts: Boolean,
    ): String {
        if (hideAmounts) return PUBLIC_NOTIFICATION_TEXT
        val cleaned = counterpartyName?.trim()
        return if (!cleaned.isNullOrEmpty()) "$amountFormatted to $cleaned" else "$amountFormatted send"
    }

    /**
     * A phone set to show all notification content ignores the public version of a PRIVATE
     * notification, so one that carries a name and amount is SECRET: kept off a secure lock screen.
     */
    fun toSortVisibility(hideAmounts: Boolean): Int =
        if (hideAmounts) NotificationCompat.VISIBILITY_PRIVATE else NotificationCompat.VISIBILITY_SECRET

    fun buildSortedConfirmationText(categoryName: String): String =
        "Sorted as ${categoryName.trim()}"

    fun resolveNewChannelImportance(legacyImportances: List<Int>): Int =
        if (legacyImportances.any { it == NotificationManager.IMPORTANCE_NONE }) {
            NotificationManager.IMPORTANCE_NONE
        } else {
            NotificationManager.IMPORTANCE_HIGH
        }

    fun areNotificationsAllowed(context: Context): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            ContextCompat.checkSelfPermission(context, Manifest.permission.POST_NOTIFICATIONS) !=
            PackageManager.PERMISSION_GRANTED
        ) {
            return false
        }
        if (!NotificationManagerCompat.from(context).areNotificationsEnabled()) {
            return false
        }
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
            ?: return true
        val current = manager.getNotificationChannel(CHANNEL_ID)
        if (current != null) {
            return current.importance != NotificationManager.IMPORTANCE_NONE
        }
        // Before to_sort_v2 is created, treat a blocked legacy channel as blocked.
        return LEGACY_CHANNEL_IDS.none { legacyId ->
            manager.getNotificationChannel(legacyId)?.importance == NotificationManager.IMPORTANCE_NONE
        }
    }

    fun notify(
        context: Context,
        txnId: String,
        amountFormatted: String,
        counterpartyName: String?,
        hideAmounts: Boolean,
        suggestions: List<CategoryAction>,
    ) {
        if (!areNotificationsAllowed(context)) {
            return
        }

        ensureChannel(context)

        val notificationId = txnId.hashCode()
        val tapIntent = Intent(context, MainActivity::class.java).apply {
            action = ACTION_SORT_TXN
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra(EXTRA_SORT_TXN_ID, txnId)
        }
        val bodyPendingIntent = PendingIntent.getActivity(
            context,
            notificationId,
            tapIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val publicNotification = NotificationCompat.Builder(context, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_notification)
            .setContentTitle(NOTIFICATION_TITLE)
            .setContentText(PUBLIC_NOTIFICATION_TEXT)
            .build()

        val text = buildToSortText(amountFormatted, counterpartyName, hideAmounts)
        val builder = NotificationCompat.Builder(context, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_notification)
            .setContentTitle(NOTIFICATION_TITLE)
            .setContentText(text)
            .setStyle(NotificationCompat.BigTextStyle().bigText(text))
            .setContentIntent(bodyPendingIntent)
            .setAutoCancel(true)
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setVisibility(toSortVisibility(hideAmounts))
            .setPublicVersion(publicNotification)

        suggestions
            .filter { it.id.isNotBlank() && it.name.isNotBlank() }
            .distinctBy { it.id }
            .take(3)
            .forEachIndexed { index, cat ->
                val actionIntent = Intent(context, ToSortActionReceiver::class.java).apply {
                    action = ACTION_SORT_CATEGORY
                    putExtra(EXTRA_SORT_TXN_ID, txnId)
                    putExtra(EXTRA_CATEGORY_ID, cat.id)
                    putExtra(EXTRA_CATEGORY_NAME, cat.name)
                }
                val actionPendingIntent = PendingIntent.getBroadcast(
                    context,
                    (notificationId * 31) + index + 1,
                    actionIntent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
                )
                builder.addAction(0, cat.name, actionPendingIntent)
            }

        NotificationManagerCompat.from(context).notify(notificationId, builder.build())
    }

    fun notifySortedConfirmation(
        context: Context,
        categoryName: String,
        undoSnapshot: UndoSnapshot,
    ) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            ContextCompat.checkSelfPermission(context, Manifest.permission.POST_NOTIFICATIONS) !=
            PackageManager.PERMISSION_GRANTED
        ) {
            return
        }

        ensureChannel(context)

        val notificationId = undoSnapshot.txnId.hashCode()
        val undoIntent = Intent(context, ToSortActionReceiver::class.java).apply {
            action = ACTION_UNDO_SORT
            putExtra(EXTRA_SORT_TXN_ID, undoSnapshot.txnId)
            putExtra(EXTRA_PRIOR_CATEGORY_ID, undoSnapshot.priorCategoryId)
            putExtra(EXTRA_PRIOR_USER_EDITED, undoSnapshot.priorUserEdited)
            putExtra(EXTRA_HAS_PRIOR_EDITED_AT, undoSnapshot.priorEditedAt != null)
            if (undoSnapshot.priorEditedAt != null) {
                putExtra(EXTRA_PRIOR_EDITED_AT, undoSnapshot.priorEditedAt)
            }
            putExtra(EXTRA_PRIOR_UPDATED_AT, undoSnapshot.priorUpdatedAt)
            putExtra(EXTRA_EXPECTED_UPDATED_AT, undoSnapshot.expectedUpdatedAt)
        }
        val undoPendingIntent = PendingIntent.getBroadcast(
            context,
            (notificationId * 31) + 99,
            undoIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val publicNotification = NotificationCompat.Builder(context, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_notification)
            .setContentTitle("MoMo send sorted")
            .setContentText("A MoMo send was sorted")
            .build()

        val notification = NotificationCompat.Builder(context, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_notification)
            .setContentTitle(buildSortedConfirmationText(categoryName))
            .setOnlyAlertOnce(true)
            .setAutoCancel(true)
            .setTimeoutAfter(CONFIRMATION_TIMEOUT_MS)
            .setPriority(NotificationCompat.PRIORITY_DEFAULT)
            .setVisibility(NotificationCompat.VISIBILITY_PRIVATE)
            .setPublicVersion(publicNotification)
            .addAction(0, "Undo", undoPendingIntent)
            .build()

        NotificationManagerCompat.from(context).notify(notificationId, notification)
    }

    fun cancel(context: Context, txnId: String) {
        NotificationManagerCompat.from(context).cancel(txnId.hashCode())
    }

    /**
     * Quiet foreground notification required by WorkManager expedited jobs on API < 31 only.
     */
    fun createBackgroundNotification(context: Context): Notification {
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
        if (manager != null && manager.getNotificationChannel(BACKGROUND_CHANNEL_ID) == null) {
            val channel = NotificationChannel(
                BACKGROUND_CHANNEL_ID,
                BACKGROUND_CHANNEL_NAME,
                NotificationManager.IMPORTANCE_LOW,
            ).apply {
                description = "Background processing for MoMo alerts"
                setShowBadge(false)
            }
            manager.createNotificationChannel(channel)
        }
        return NotificationCompat.Builder(context, BACKGROUND_CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_notification)
            .setContentTitle("Updating MoMo ledger")
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setOngoing(true)
            .build()
    }

    fun ensureChannel(context: Context) {
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
            ?: return

        val legacyImportances = mutableListOf<Int>()
        for (legacyId in LEGACY_CHANNEL_IDS) {
            val legacy = manager.getNotificationChannel(legacyId)
            if (legacy != null) {
                legacyImportances.add(legacy.importance)
                manager.deleteNotificationChannel(legacyId)
            }
        }

        if (manager.getNotificationChannel(CHANNEL_ID) != null) return
        val importance = resolveNewChannelImportance(legacyImportances)
        val channel = NotificationChannel(
            CHANNEL_ID,
            CHANNEL_NAME,
            importance,
        ).apply {
            description = "Prompts to sort new MTN MoMo sends"
        }
        manager.createNotificationChannel(channel)
    }
}
