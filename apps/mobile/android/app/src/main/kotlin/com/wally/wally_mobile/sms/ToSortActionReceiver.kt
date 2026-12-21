package com.wally.wally_mobile.sms

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import androidx.work.workDataOf

/**
 * Non-exported receiver for heads-up `To sort` notification category and Undo buttons (§6.3.1).
 * Delegates all DB writes to [NotificationSortWorker] running a headless Dart engine (NFR-OP-04).
 */
class ToSortActionReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        val action = intent?.action ?: return
        val txnId = intent.getStringExtra(ToSortNotifier.EXTRA_SORT_TXN_ID)?.trim()
        if (txnId.isNullOrEmpty()) return

        when (action) {
            ToSortNotifier.ACTION_SORT_CATEGORY -> {
                val categoryId = intent.getStringExtra(ToSortNotifier.EXTRA_CATEGORY_ID)?.trim()
                if (categoryId.isNullOrEmpty()) return
                val data = workDataOf(
                    NotificationSortWorker.KEY_ACTION_TYPE to NotificationSortWorker.ACTION_TYPE_SORT,
                    NotificationSortWorker.KEY_TXN_ID to txnId,
                    NotificationSortWorker.KEY_CATEGORY_ID to categoryId,
                )
                NotificationSortWorker.enqueue(context, data)
            }

            ToSortNotifier.ACTION_UNDO_SORT -> {
                val priorCategoryId =
                    intent.getStringExtra(ToSortNotifier.EXTRA_PRIOR_CATEGORY_ID)?.trim()
                if (priorCategoryId.isNullOrEmpty()) return
                if (!intent.hasExtra(ToSortNotifier.EXTRA_PRIOR_UPDATED_AT) ||
                    !intent.hasExtra(ToSortNotifier.EXTRA_EXPECTED_UPDATED_AT)
                ) {
                    return
                }
                val hasPriorEditedAt =
                    intent.getBooleanExtra(ToSortNotifier.EXTRA_HAS_PRIOR_EDITED_AT, false)
                val priorEditedAt = if (hasPriorEditedAt) {
                    intent.getLongExtra(ToSortNotifier.EXTRA_PRIOR_EDITED_AT, 0L)
                } else {
                    NotificationSortWorker.NO_EDITED_AT_SENTINEL
                }
                val data = workDataOf(
                    NotificationSortWorker.KEY_ACTION_TYPE to NotificationSortWorker.ACTION_TYPE_UNDO,
                    NotificationSortWorker.KEY_TXN_ID to txnId,
                    NotificationSortWorker.KEY_PRIOR_CATEGORY_ID to priorCategoryId,
                    NotificationSortWorker.KEY_PRIOR_USER_EDITED to
                        intent.getBooleanExtra(ToSortNotifier.EXTRA_PRIOR_USER_EDITED, false),
                    NotificationSortWorker.KEY_HAS_PRIOR_EDITED_AT to hasPriorEditedAt,
                    NotificationSortWorker.KEY_PRIOR_EDITED_AT to priorEditedAt,
                    NotificationSortWorker.KEY_PRIOR_UPDATED_AT to
                        intent.getLongExtra(ToSortNotifier.EXTRA_PRIOR_UPDATED_AT, 0L),
                    NotificationSortWorker.KEY_EXPECTED_UPDATED_AT to
                        intent.getLongExtra(ToSortNotifier.EXTRA_EXPECTED_UPDATED_AT, 0L),
                )
                NotificationSortWorker.enqueue(context, data)
            }
        }
    }
}
