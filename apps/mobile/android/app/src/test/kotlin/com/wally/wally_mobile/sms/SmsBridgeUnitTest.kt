package com.wally.wally_mobile.sms

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder
import java.io.File

class SmsBridgeUnitTest {

    @Rule
    @JvmField
    val tempFolder = TemporaryFolder()

    @Test
    fun senderAllowlistMatchesMobileMoneyCaseInsensitively() {
        assertTrue(SenderAllowlist.isAllowlisted("MobileMoney"))
        assertTrue(SenderAllowlist.isAllowlisted("mobilemoney"))
        assertTrue(SenderAllowlist.isAllowlisted("MOBILEMONEY"))

        assertFalse(SenderAllowlist.isAllowlisted("MTN"))
        assertFalse(SenderAllowlist.isAllowlisted("1234"))
        assertFalse(SenderAllowlist.isAllowlisted(""))
        assertFalse(SenderAllowlist.isAllowlisted("   "))
        assertFalse(SenderAllowlist.isAllowlisted(null))
    }

    @Test
    fun buildQueryArgsFormatsSingleAndMultiSenderSelectionsWithOptionalSince() {
        val singleNoSince = SmsCursorStore.buildQueryArgs(listOf("MobileMoney"), null)
        assertEquals("address = ? COLLATE NOCASE", singleNoSince.selection)
        assertEquals(listOf("MobileMoney"), singleNoSince.selectionArgs.toList())
        assertEquals("date ASC, _id ASC", singleNoSince.sortOrder)

        val singleWithSince = SmsCursorStore.buildQueryArgs(listOf("MobileMoney"), 1700000000000L)
        assertEquals("(address = ? COLLATE NOCASE) AND date > ?", singleWithSince.selection)
        assertEquals(listOf("MobileMoney", "1700000000000"), singleWithSince.selectionArgs.toList())
        assertEquals("date ASC, _id ASC", singleWithSince.sortOrder)

        val multiWithSince = SmsCursorStore.buildQueryArgs(
            listOf("MobileMoney", "MTNMoMo"),
            1700000000000L,
        )
        assertEquals(
            "(address = ? COLLATE NOCASE OR address = ? COLLATE NOCASE) AND date > ?",
            multiWithSince.selection,
        )
        assertEquals(
            listOf("MobileMoney", "MTNMoMo", "1700000000000"),
            multiWithSince.selectionArgs.toList(),
        )
        assertEquals("date ASC, _id ASC", multiWithSince.sortOrder)
    }

    @Test
    fun joinBySenderReassemblesMultipartPdusInOrderPerSender() {
        val parts = listOf(
            SmsPart("MobileMoney", "Payment received for "),
            SmsPart("OtherBank", "Alert 1 "),
            SmsPart("MobileMoney", "GHS 45.00 from Ama Mensah. "),
            SmsPart("OtherBank", "Balance 100."),
            SmsPart("MobileMoney", "Transaction ID: 123456789."),
        )

        val joined = joinBySender(parts)
        assertEquals(2, joined.size)
        assertEquals(
            SmsPart(
                "MobileMoney",
                "Payment received for GHS 45.00 from Ama Mensah. Transaction ID: 123456789.",
            ),
            joined[0],
        )
        assertEquals(SmsPart("OtherBank", "Alert 1 Balance 100."), joined[1])
    }

    @Test
    fun pendingSmsQueueMaintainsFifoAndHandlesCorruptLines() {
        val queueFile = File(tempFolder.root, "pending_sms_queue.jsonl")
        val queue = PendingSmsQueue(queueFile)

        val first = PendingSmsEntry(
            address = "MobileMoney",
            body = "Payment received\nGHS 45.00 \"ref\"",
            receivedAt = 1700000001000L,
        )
        val second = PendingSmsEntry(
            address = "MobileMoney",
            body = "Cash Out GH₵50.00\\fee 0.50",
            receivedAt = 1700000002000L,
        )
        queue.enqueueAll(listOf(first, second))

        // Inject blank and corrupt lines to verify resilient recovery without throwing.
        queueFile.appendText("\n{corrupt json line\n{\"address\":\"MobileMoney\"}\n")

        val drained = queue.drainAll()
        assertEquals(listOf(first, second), drained)

        val secondDrain = queue.drainAll()
        assertEquals(emptyList<PendingSmsEntry>(), secondDrain)
    }

    @Test
    fun cursorLifecycleClosesPriorCursorOnReopenAndClosesOnEofOrClose() {
        val cursors = mutableListOf<FakeSmsRowCursor>()
        val store = SmsCursorStore { spec ->
            val rows = when (spec.selectionArgs.firstOrNull()) {
                "empty" -> emptyList()
                else -> listOf(
                    InboxSmsRow(1L, "MobileMoney", "body-1", 1000L),
                    InboxSmsRow(2L, "MobileMoney", "body-2", 2000L),
                    InboxSmsRow(3L, "MobileMoney", "body-3", 3000L),
                )
            }
            FakeSmsRowCursor(rows).also { cursors.add(it) }
        }

        // Open first cursor and read 1 page (still open), then reopen -> prior must close.
        assertEquals(3, store.open(listOf("MobileMoney"), null))
        val firstPage = store.nextPage(2)
        assertEquals(2, firstPage.size)
        assertFalse(cursors[0].closed)

        assertEquals(3, store.open(listOf("MobileMoney"), 500L))
        assertTrue(cursors[0].closed)
        assertFalse(cursors[1].closed)

        // Read page of 2 (leaves 1 row), then next page hits EOF and closes cursor automatically.
        assertEquals(2, store.nextPage(2).size)
        assertFalse(cursors[1].closed)
        val tailPage = store.nextPage(2)
        assertEquals(1, tailPage.size)
        assertEquals(3L, tailPage[0].smsId)
        assertTrue(cursors[1].closed)
        assertEquals(emptyList<InboxSmsRow>(), store.nextPage(2))

        // Explicit close() on empty/active cursor closes cleanly and is idempotent.
        assertEquals(0, store.open(listOf("empty"), null))
        assertFalse(cursors[2].closed)
        store.close()
        assertTrue(cursors[2].closed)
        store.close()
        assertTrue(cursors[2].closed)

        // Invalid reopen after opening closes the active cursor before throwing.
        assertEquals(3, store.open(listOf("MobileMoney"), null))
        assertFalse(cursors[3].closed)
        try {
            store.open(emptyList(), null)
        } catch (_: IllegalArgumentException) {
            // expected
        }
        assertTrue(cursors[3].closed)
    }

    private class FakeSmsRowCursor(
        private val rows: List<InboxSmsRow>,
    ) : SmsRowCursor {
        private var index = -1
        var closed: Boolean = false
            private set

        override val count: Int
            get() = rows.size

        override fun moveToNext(): Boolean {
            if (closed) return false
            val next = index + 1
            return if (next < rows.size) {
                index = next
                true
            } else {
                false
            }
        }

        override fun currentRow(): InboxSmsRow = rows[index]

        override fun close() {
            closed = true
        }
    }
}
