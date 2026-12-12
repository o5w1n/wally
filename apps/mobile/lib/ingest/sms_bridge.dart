/// Outcome of requesting Android runtime SMS permissions (`READ_SMS` + `RECEIVE_SMS`).
enum PermissionRequestOutcome {
  granted,
  denied,
  restricted,
}

/// Raw inbox row returned by the native `SmsBridge` cursor.
class InboxSmsRecord {
  final int smsId;
  final String address;
  final String body;
  final int dateUtcMs;

  const InboxSmsRecord({
    required this.smsId,
    required this.address,
    required this.body,
    required this.dateUtcMs,
  });
}

/// Pending SMS captured by the native broadcast receiver or background catch-up queue.
class PendingSmsRecord {
  final String address;
  final String body;
  final int receivedAtUtcMs;

  const PendingSmsRecord({
    required this.address,
    required this.body,
    required this.receivedAtUtcMs,
  });
}

/// Platform boundary for Android SMS permissions, paged inbox access, and live queue draining.
abstract interface class SmsBridge {
  Future<bool> checkPermission();

  Future<PermissionRequestOutcome> requestPermission();

  Future<bool> openAppSettings();

  Future<int> openInboxCursor({
    required List<String> senders,
    int? sinceUtcMs,
  });

  Future<List<InboxSmsRecord>> nextInboxPage({int pageSize = 200});

  Future<void> closeInboxCursor();

  /// Returns queued live SMS. They stay queued until [ackPendingSms].
  Future<List<PendingSmsRecord>> stagePendingSms();

  /// Discards the SMS returned by the last [stagePendingSms].
  Future<void> ackPendingSms();

  Future<void> scheduleDailyCatchUp();

  /// Posts a local notification prompting the user to sort a new send.
  Future<void> postToSortNotification({
    required String txnId,
    required String amountFormatted,
    String? counterpartyName,
  });

  /// Returns and clears any transaction ID from a tapped To Sort notification.
  Future<String?> consumeInitialSortTxnId();

  /// Opens the Android system share sheet with [text].
  Future<void> shareText({required String text, String? subject});

  /// Opens the Android system share sheet for an exported file.
  Future<void> shareFile({
    required String filePath,
    required String mimeType,
    String? subject,
  });

  /// Deletes all queued and staged native pending SMS entries.
  Future<void> clearPendingSmsQueue();

  /// Returns `true` if device biometric or screen lock authentication is available.
  Future<bool> canAuthenticateBiometric();

  /// Prompts the user with the system biometric / device credential prompt.
  Future<bool> authenticateBiometric({required String reason});

  /// Turns `FLAG_SECURE` on or off for the main window (app lock privacy).
  Future<void> setScreenSecure({required bool secure});

  /// Signals completion of the headless live-drain Dart entrypoint to Kotlin.
  Future<void> completeLiveDrain({required bool success});
}
