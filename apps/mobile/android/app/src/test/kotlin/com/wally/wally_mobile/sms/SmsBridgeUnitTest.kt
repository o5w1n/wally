package com.wally.wally_mobile.sms

import android.database.Cursor
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder
import java.io.File
import java.lang.reflect.Proxy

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

        assertEquals(listOf(first, second), queue.stageAll())

        // Unacknowledged entries stay staged so a crash before ack loses nothing.
        assertEquals(listOf(first, second), queue.stageAll())

        queue.ack()
        assertEquals(emptyList<PendingSmsEntry>(), queue.stageAll())
    }

    @Test
    fun pendingSmsQueueAckKeepsEntriesEnqueuedAfterStaging() {
        val queueFile = File(tempFolder.root, "pending_sms_queue.jsonl")
        val queue = PendingSmsQueue(queueFile)
        val staged = PendingSmsEntry(address = "MobileMoney", body = "Staged", receivedAt = 1L)
        val late = PendingSmsEntry(address = "MobileMoney", body = "Late", receivedAt = 2L)

        queue.enqueueAll(listOf(staged))
        assertEquals(listOf(staged), queue.stageAll())
        queue.enqueueAll(listOf(late))
        queue.ack()

        assertEquals(listOf(late), queue.stageAll())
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

    @Test
    fun joinBySenderNormalizesSenderCasingAndWhitespace() {
        val parts = listOf(
            SmsPart(" MobileMoney ", "Part 1 "),
            SmsPart("mobilemoney", "Part 2 "),
            SmsPart("MOBILEMONEY", "Part 3"),
            SmsPart("OtherBank", "Notice"),
        )

        val joined = joinBySender(parts)
        assertEquals(2, joined.size)
        assertEquals(SmsPart("MobileMoney", "Part 1 Part 2 Part 3"), joined[0])
        assertEquals(SmsPart("OtherBank", "Notice"), joined[1])
    }

    @Test
    fun pendingSmsQueueRecoversLeftoverDrainingFileBeforeCurrentQueue() {
        val queueFile = File(tempFolder.root, "pending_sms_queue.jsonl")
        val drainingFile = File(tempFolder.root, "pending_sms_queue.jsonl.draining")
        val queue = PendingSmsQueue(queueFile)

        val recovered = PendingSmsEntry(
            address = "MobileMoney",
            body = "Recovered body",
            receivedAt = 1700000001000L,
        )
        val current = PendingSmsEntry(
            address = "MobileMoney",
            body = "Current body",
            receivedAt = 1700000002000L,
        )
        drainingFile.writeText(PendingSmsQueue.encodeLine(recovered) + "\n", Charsets.UTF_8)
        queue.enqueueAll(listOf(current))

        assertEquals(listOf(recovered, current), queue.stageAll())
        assertFalse(queueFile.exists())

        queue.ack()
        assertFalse(drainingFile.exists())
    }

    @Test
    fun pendingSmsQueueClearAllDeletesBothQueueAndDrainingFiles() {
        val queueFile = File(tempFolder.root, "pending_sms_queue.jsonl")
        val drainingFile = File(tempFolder.root, "pending_sms_queue.jsonl.draining")
        val queue = PendingSmsQueue(queueFile)

        queue.enqueueAll(
            listOf(PendingSmsEntry(address = "MobileMoney", body = "First", receivedAt = 1L)),
        )
        assertEquals(1, queue.stageAll().size)
        queue.enqueueAll(
            listOf(PendingSmsEntry(address = "MobileMoney", body = "Second", receivedAt = 2L)),
        )
        assertTrue(queueFile.exists())
        assertTrue(drainingFile.exists())

        queue.clearAll()
        assertFalse(queueFile.exists())
        assertFalse(drainingFile.exists())
        assertEquals(emptyList<PendingSmsEntry>(), queue.stageAll())
    }

    @Test
    fun cursorWrapClosesRawCursorOnInitExceptionAndStoreClosesOnNextPageError() {
        var closedRawCursor = false
        val brokenCursor = Proxy.newProxyInstance(
            Cursor::class.java.classLoader,
            arrayOf(Cursor::class.java),
        ) { _, method, _ ->
            when (method.name) {
                "getColumnIndexOrThrow" -> throw IllegalArgumentException("Missing column")
                "close" -> {
                    closedRawCursor = true
                    null
                }
                else -> null
            }
        } as Cursor

        var threwInit = false
        try {
            SmsCursorStore.wrapAndroidCursor(brokenCursor)
        } catch (_: IllegalArgumentException) {
            threwInit = true
        }
        assertTrue(threwInit)
        assertTrue(closedRawCursor)

        val failingRowCursor = object : SmsRowCursor {
            var closed = false
            override val count: Int = 1
            override fun moveToNext(): Boolean = true
            override fun currentRow(): InboxSmsRow {
                throw IllegalStateException("Simulated read error")
            }
            override fun close() {
                closed = true
            }
        }
        val store = SmsCursorStore { failingRowCursor }
        assertEquals(1, store.open(listOf("MobileMoney"), null))

        var threwRead = false
        try {
            store.nextPage(10)
        } catch (_: IllegalStateException) {
            threwRead = true
        }
        assertTrue(threwRead)
        assertTrue(failingRowCursor.closed)
    }

    @Test
    fun toSortNotifierFormatsTextBlurConfirmationAndChannelUpgrade() {
        assertEquals(
            "GH₵45.00 to Kwame Boateng",
            ToSortNotifier.buildToSortText("GH₵45.00", "Kwame Boateng", hideAmounts = false),
        )
        assertEquals(
            "GH₵45.00 to Ama Mensah",
            ToSortNotifier.buildToSortText("GH₵45.00", "  Ama Mensah  ", hideAmounts = false),
        )
        assertEquals(
            "GH₵45.00 send",
            ToSortNotifier.buildToSortText("GH₵45.00", null, hideAmounts = false),
        )
        assertEquals(
            "A MoMo send to sort",
            ToSortNotifier.buildToSortText("GH₵45.00", "Kwame Boateng", hideAmounts = true),
        )
        assertEquals(
            "A MoMo send to sort",
            ToSortNotifier.buildToSortText("GH₵45.00", "   ", hideAmounts = true),
        )
        assertEquals(
            android.app.Notification.VISIBILITY_SECRET,
            ToSortNotifier.toSortVisibility(hideAmounts = false),
        )
        assertEquals(
            android.app.Notification.VISIBILITY_PRIVATE,
            ToSortNotifier.toSortVisibility(hideAmounts = true),
        )
        assertEquals(
            "Sorted as Food & Market",
            ToSortNotifier.buildSortedConfirmationText("  Food & Market "),
        )
        assertEquals(
            android.app.NotificationManager.IMPORTANCE_HIGH,
            ToSortNotifier.resolveNewChannelImportance(emptyList()),
        )
        assertEquals(
            android.app.NotificationManager.IMPORTANCE_HIGH,
            ToSortNotifier.resolveNewChannelImportance(
                listOf(android.app.NotificationManager.IMPORTANCE_DEFAULT),
            ),
        )
        assertEquals(
            android.app.NotificationManager.IMPORTANCE_NONE,
            ToSortNotifier.resolveNewChannelImportance(
                listOf(
                    android.app.NotificationManager.IMPORTANCE_DEFAULT,
                    android.app.NotificationManager.IMPORTANCE_NONE,
                ),
            ),
        )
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
