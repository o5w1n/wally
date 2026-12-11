package com.wally.wally_mobile.sms

import android.content.ContentResolver
import android.database.Cursor
import android.provider.Telephony

data class QuerySpec(
    val selection: String,
    val selectionArgs: Array<String>,
    val sortOrder: String,
) {
    override fun equals(other: Any?): Boolean {
        if (this === other) return true
        if (other !is QuerySpec) return false
        return selection == other.selection &&
            selectionArgs.contentEquals(other.selectionArgs) &&
            sortOrder == other.sortOrder
    }

    override fun hashCode(): Int {
        var result = selection.hashCode()
        result = 31 * result + selectionArgs.contentHashCode()
        result = 31 * result + sortOrder.hashCode()
        return result
    }
}

data class InboxSmsRow(
    val smsId: Long,
    val address: String,
    val body: String,
    val date: Long,
) {
    fun toMap(): Map<String, Any> = mapOf(
        "smsId" to smsId,
        "address" to address,
        "body" to body,
        "date" to date,
    )
}

interface SmsRowCursor : AutoCloseable {
    val count: Int
    fun moveToNext(): Boolean
    fun currentRow(): InboxSmsRow
}

class AndroidSmsRowCursor(private val cursor: Cursor) : SmsRowCursor {
    private val idCol = cursor.getColumnIndexOrThrow(Telephony.Sms._ID)
    private val addressCol = cursor.getColumnIndexOrThrow(Telephony.Sms.ADDRESS)
    private val bodyCol = cursor.getColumnIndexOrThrow(Telephony.Sms.BODY)
    private val dateCol = cursor.getColumnIndexOrThrow(Telephony.Sms.DATE)

    override val count: Int
        get() = cursor.count

    override fun moveToNext(): Boolean = cursor.moveToNext()

    override fun currentRow(): InboxSmsRow = InboxSmsRow(
        smsId = cursor.getLong(idCol),
        address = cursor.getString(addressCol).orEmpty(),
        body = cursor.getString(bodyCol).orEmpty(),
        date = cursor.getLong(dateCol),
    )

    override fun close() {
        cursor.close()
    }
}

/**
 * Holds at most one active SMS inbox cursor so Dart can page oldest-first without
 * leaking binder file descriptors across re-opens, EOF, errors, or mid-scan cancellation.
 */
class SmsCursorStore(
    private val cursorOpener: (QuerySpec) -> SmsRowCursor?,
) {
    private val lock = Any()
    private var activeCursor: SmsRowCursor? = null

    fun open(senders: List<String>, sinceUtcMs: Long?): Int {
        synchronized(lock) {
            closeLocked()
            val spec = buildQueryArgs(senders, sinceUtcMs)
            val cursor = cursorOpener(spec)
                ?: throw IllegalStateException("SMS content provider unavailable.")
            return try {
                val total = cursor.count
                activeCursor = cursor
                total
            } catch (t: Throwable) {
                closeQuietly(cursor)
                activeCursor = null
                throw t
            }
        }
    }

    fun nextPage(pageSize: Int): List<InboxSmsRow> {
        require(pageSize > 0) { "pageSize must be positive." }
        synchronized(lock) {
            val cursor = activeCursor ?: return emptyList()
            return try {
                val rows = ArrayList<InboxSmsRow>(minOf(pageSize, DEFAULT_PAGE_CAPACITY))
                var hitEof = false
                while (rows.size < pageSize) {
                    if (!cursor.moveToNext()) {
                        hitEof = true
                        break
                    }
                    rows.add(cursor.currentRow())
                }
                if (hitEof) {
                    closeLocked()
                }
                rows
            } catch (t: Throwable) {
                closeLocked()
                throw t
            }
        }
    }

    fun close() {
        synchronized(lock) {
            closeLocked()
        }
    }

    private fun closeLocked() {
        val cursor = activeCursor
        activeCursor = null
        if (cursor != null) {
            closeQuietly(cursor)
        }
    }

    private fun closeQuietly(cursor: AutoCloseable) {
        try {
            cursor.close()
        } catch (_: Exception) {
            // Best-effort cleanup; ignore secondary close errors.
        }
    }

    companion object {
        // Explicit Telephony.Sms column strings keep buildQueryArgs pure-JVM testable.
        private const val COLUMN_ID = "_id"
        private const val COLUMN_ADDRESS = "address"
        private const val COLUMN_BODY = "body"
        private const val COLUMN_DATE = "date"
        private const val DEFAULT_PAGE_CAPACITY = 200

        val PROJECTION: Array<String> = arrayOf(
            COLUMN_ID,
            COLUMN_ADDRESS,
            COLUMN_BODY,
            COLUMN_DATE,
        )

        const val SORT_ORDER_ASC = "$COLUMN_DATE ASC, $COLUMN_ID ASC"

        fun buildQueryArgs(senders: List<String>, sinceUtcMs: Long?): QuerySpec {
            require(senders.isNotEmpty() && senders.all { it.isNotBlank() }) {
                "senders must contain at least one non-blank sender."
            }
            val senderClause = List(senders.size) { "$COLUMN_ADDRESS = ? COLLATE NOCASE" }
                .joinToString(" OR ")
            return if (sinceUtcMs == null) {
                QuerySpec(
                    selection = senderClause,
                    selectionArgs = senders.toTypedArray(),
                    sortOrder = SORT_ORDER_ASC,
                )
            } else {
                QuerySpec(
                    selection = "($senderClause) AND $COLUMN_DATE > ?",
                    selectionArgs = (senders + sinceUtcMs.toString()).toTypedArray(),
                    sortOrder = SORT_ORDER_ASC,
                )
            }
        }

        fun forContentResolver(resolver: ContentResolver): SmsCursorStore = SmsCursorStore { spec ->
            val rawCursor = resolver.query(
                Telephony.Sms.Inbox.CONTENT_URI,
                PROJECTION,
                spec.selection,
                spec.selectionArgs,
                spec.sortOrder,
            ) ?: return@SmsCursorStore null
            wrapAndroidCursor(rawCursor)
        }

        internal fun wrapAndroidCursor(rawCursor: Cursor): AndroidSmsRowCursor =
            try {
                AndroidSmsRowCursor(rawCursor)
            } catch (t: Throwable) {
                try {
                    rawCursor.close()
                } catch (_: Exception) {
                    // Best-effort cleanup; ignore secondary close errors.
                }
                throw t
            }
    }
}
