package com.wally.wally_mobile.sms

/**
 * Allowlist of MoMo sender IDs read from the Android SMS inbox or live broadcasts.
 * Matching is case-insensitive so non-MoMo messages (OTPs, banks, personal SMS) are never read.
 */
object SenderAllowlist {
    val DEFAULT_SENDERS: List<String> = listOf("MobileMoney")

    fun isAllowlisted(
        sender: String?,
        allowlist: List<String> = DEFAULT_SENDERS,
    ): Boolean {
        val candidate = sender?.trim()?.takeIf { it.isNotEmpty() } ?: return false
        return allowlist.any { allowed ->
            val target = allowed.trim()
            target.isNotEmpty() && target.equals(candidate, ignoreCase = true)
        }
    }
}
