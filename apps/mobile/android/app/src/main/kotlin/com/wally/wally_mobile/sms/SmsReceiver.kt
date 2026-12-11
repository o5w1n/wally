package com.wally.wally_mobile.sms

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.provider.Telephony
import android.util.Log
import java.util.Locale
import java.util.concurrent.Executors

data class SmsPart(val sender: String, val body: String)

/** Multipart SMS arrive as several PDUs; join them per sender, keeping arrival order. */
fun joinBySender(parts: List<SmsPart>): List<SmsPart> =
    parts.groupBy { it.sender.trim().lowercase(Locale.ROOT) }
        .values
        .map { group ->
            SmsPart(
                sender = group.first().sender.trim(),
                body = group.joinToString("") { it.body },
            )
        }

/**
 * Receives incoming SMS broadcasts, reassembles multipart PDUs per sender, drops non-allowlisted
 * senders immediately, and appends allowlisted messages to [PendingSmsQueue] with zero parsing or SMS logging.
 */
class SmsReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != Telephony.Sms.Intents.SMS_RECEIVED_ACTION) return
        val pdus = Telephony.Sms.Intents.getMessagesFromIntent(intent).orEmpty()
        val parts = pdus.mapNotNull { pdu ->
            val sender = pdu?.displayOriginatingAddress ?: return@mapNotNull null
            if (!SenderAllowlist.isAllowlisted(sender)) return@mapNotNull null
            SmsPart(sender.trim(), pdu.displayMessageBody.orEmpty())
        }
        val allowlisted = joinBySender(parts).filter { part ->
            part.body.isNotBlank()
        }
        if (allowlisted.isEmpty()) return

        val appContext = context.applicationContext ?: context
        val receivedAt = System.currentTimeMillis()
        val entries = allowlisted.map { part ->
            PendingSmsEntry(
                address = part.sender,
                body = part.body,
                receivedAt = receivedAt,
            )
        }

        val pendingResult = goAsync()
        IO_EXECUTOR.execute {
            try {
                PendingSmsQueue(PendingSmsQueue.defaultFile(appContext)).enqueueAll(entries)
                LiveDrainWorker.enqueue(appContext)
            } catch (e: Exception) {
                Log.w(TAG, "Failed to queue incoming SMS (${e::class.java.simpleName})")
            } finally {
                pendingResult.finish()
            }
        }
    }

    companion object {
        private const val TAG = "WallySmsReceiver"
        private val IO_EXECUTOR = Executors.newSingleThreadExecutor()
    }
}
