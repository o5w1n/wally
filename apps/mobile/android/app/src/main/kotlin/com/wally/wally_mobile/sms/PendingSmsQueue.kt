package com.wally.wally_mobile.sms

import android.content.Context
import java.io.BufferedWriter
import java.io.File
import java.io.FileOutputStream
import java.io.OutputStreamWriter

data class PendingSmsEntry(
    val address: String,
    val body: String,
    val receivedAt: Long,
) {
    fun toMap(): Map<String, Any> = mapOf(
        "address" to address,
        "body" to body,
        "receivedAt" to receivedAt,
    )
}

/**
 * Append-only private JSON-lines queue for live/catch-up allowlisted SMS waiting for Dart ingestion.
 * Uses pure-Kotlin JSON serialization so it runs identically on Android and JVM unit tests without org.json stubs.
 */
class PendingSmsQueue(private val file: File) {

    fun enqueueAll(entries: List<PendingSmsEntry>) {
        if (entries.isEmpty()) return
        synchronized(FILE_LOCK) {
            file.parentFile?.mkdirs()
            BufferedWriter(OutputStreamWriter(FileOutputStream(file, true), Charsets.UTF_8)).use { writer ->
                for (entry in entries) {
                    writer.write(encodeLine(entry))
                    writer.newLine()
                }
                writer.flush()
            }
        }
    }

    /**
     * Moves queued entries into the staging file and returns everything staged. Entries stay
     * staged, and are returned again, until [ack] confirms Dart has stored them.
     */
    fun stageAll(): List<PendingSmsEntry> {
        synchronized(FILE_LOCK) {
            val staging = stagingFile()
            if (file.exists()) {
                staging.appendBytes(file.readBytes())
                if (!file.delete()) {
                    file.writeText("", Charsets.UTF_8)
                }
            }
            if (!staging.exists()) return emptyList()
            val entries = mutableListOf<PendingSmsEntry>()
            readEntriesFromFile(staging, entries)
            return entries
        }
    }

    /** Discards staged entries. Entries enqueued after the last [stageAll] are kept. */
    fun ack() {
        synchronized(FILE_LOCK) {
            stagingFile().delete()
        }
    }

    /** Deletes both queued and staged pending SMS entries (used on Delete all data). */
    fun clearAll() {
        synchronized(FILE_LOCK) {
            file.delete()
            stagingFile().delete()
        }
    }

    private fun stagingFile(): File = File(file.parentFile, "${file.name}.draining")

    private fun readEntriesFromFile(source: File, out: MutableList<PendingSmsEntry>) {
        source.bufferedReader(Charsets.UTF_8).useLines { lines ->
            for (line in lines) {
                val entry = decodeLine(line)
                if (entry != null) {
                    out.add(entry)
                }
            }
        }
    }

    companion object {
        private const val DEFAULT_FILE_NAME = "pending_sms_queue.jsonl"
        private val FILE_LOCK = Any()

        fun defaultFile(context: Context): File = File(context.filesDir, DEFAULT_FILE_NAME)

        internal fun encodeLine(entry: PendingSmsEntry): String = buildString {
            append("{\"address\":")
            appendJsonString(this, entry.address)
            append(",\"body\":")
            appendJsonString(this, entry.body)
            append(",\"receivedAt\":")
            append(entry.receivedAt)
            append('}')
        }

        internal fun decodeLine(line: String): PendingSmsEntry? {
            val trimmed = line.trim()
            if (trimmed.isEmpty()) return null
            val parser = JsonLineParser(trimmed)
            return parser.parseEntry()
        }

        private fun appendJsonString(out: StringBuilder, value: String) {
            out.append('"')
            for (ch in value) {
                when (ch) {
                    '\\' -> out.append("\\\\")
                    '"' -> out.append("\\\"")
                    '\b' -> out.append("\\b")
                    '\u000C' -> out.append("\\f")
                    '\n' -> out.append("\\n")
                    '\r' -> out.append("\\r")
                    '\t' -> out.append("\\t")
                    else -> {
                        if (ch.code < 0x20) {
                            out.append("\\u")
                            out.append(ch.code.toString(16).padStart(4, '0'))
                        } else {
                            out.append(ch)
                        }
                    }
                }
            }
            out.append('"')
        }
    }

    private class JsonLineParser(private val input: String) {
        private var pos = 0

        fun parseEntry(): PendingSmsEntry? {
            skipWhitespace()
            if (!consume('{')) return null
            skipWhitespace()
            if (peek() == '}') return null

            var address: String? = null
            var body: String? = null
            var receivedAt: Long? = null

            while (true) {
                skipWhitespace()
                val key = parseString() ?: return null
                skipWhitespace()
                if (!consume(':')) return null
                skipWhitespace()

                when (key) {
                    "address" -> address = parseString() ?: return null
                    "body" -> body = parseString() ?: return null
                    "receivedAt" -> receivedAt = parseLong() ?: return null
                    else -> if (!skipValue()) return null
                }

                skipWhitespace()
                if (consume(',')) {
                    continue
                }
                if (consume('}')) {
                    break
                }
                return null
            }

            skipWhitespace()
            if (pos != input.length) return null
            if (address == null || body == null || receivedAt == null) return null
            return PendingSmsEntry(address = address, body = body, receivedAt = receivedAt)
        }

        private fun parseString(): String? {
            if (!consume('"')) return null
            val sb = StringBuilder()
            while (pos < input.length) {
                val ch = input[pos++]
                when (ch) {
                    '"' -> return sb.toString()
                    '\\' -> {
                        if (pos >= input.length) return null
                        val escaped = input[pos++]
                        when (escaped) {
                            '"' -> sb.append('"')
                            '\\' -> sb.append('\\')
                            '/' -> sb.append('/')
                            'b' -> sb.append('\b')
                            'f' -> sb.append('\u000C')
                            'n' -> sb.append('\n')
                            'r' -> sb.append('\r')
                            't' -> sb.append('\t')
                            'u' -> {
                                if (pos + 4 > input.length) return null
                                val code = input.substring(pos, pos + 4).toIntOrNull(16) ?: return null
                                sb.append(code.toChar())
                                pos += 4
                            }
                            else -> return null
                        }
                    }
                    else -> sb.append(ch)
                }
            }
            return null
        }

        private fun parseLong(): Long? {
            val start = pos
            if (pos < input.length && input[pos] == '-') pos++
            val digitStart = pos
            while (pos < input.length && input[pos].isDigit()) pos++
            if (pos == digitStart) return null
            return input.substring(start, pos).toLongOrNull()
        }

        private fun skipValue(): Boolean {
            if (pos >= input.length) return false
            return when (input[pos]) {
                '"' -> parseString() != null
                in '0'..'9', '-' -> parseLong() != null
                't' -> consumeLiteral("true")
                'f' -> consumeLiteral("false")
                'n' -> consumeLiteral("null")
                else -> false
            }
        }

        private fun consumeLiteral(literal: String): Boolean {
            if (!input.startsWith(literal, pos)) return false
            pos += literal.length
            return true
        }

        private fun skipWhitespace() {
            while (pos < input.length && input[pos].isWhitespace()) pos++
        }

        private fun peek(): Char? = if (pos < input.length) input[pos] else null

        private fun consume(expected: Char): Boolean {
            if (pos < input.length && input[pos] == expected) {
                pos++
                return true
            }
            return false
        }
    }
}
