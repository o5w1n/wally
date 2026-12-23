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

/// Category action button passed with a heads-up `To sort` notification (§6.3.1).
class NotificationCategoryOption {
  final String id;
  final String name;

  const NotificationCategoryOption({
    required this.id,
    required this.name,
  });

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is NotificationCategoryOption &&
            other.id == id &&
            other.name == name;
  }

  @override
  int get hashCode => Object.hash(id, name);
}

/// Prior transaction snapshot carried in a notification Undo button so Undo
/// works after the headless engine that performed the sort has exited (§6.3.1).
class NotificationUndoSnapshot {
  final String txnId;
  final String priorCategoryId;
  final bool priorUserEdited;
  final int? priorEditedAt;
  final int priorUpdatedAt;
  final int expectedUpdatedAt;

  const NotificationUndoSnapshot({
    required this.txnId,
    required this.priorCategoryId,
    required this.priorUserEdited,
    required this.priorEditedAt,
    required this.priorUpdatedAt,
    required this.expectedUpdatedAt,
  });
}

/// Pending headless action dispatched from a `To sort` notification button (§6.3.1).
sealed class PendingNotificationAction {
  const PendingNotificationAction();
}

/// Sort one unruled send into [categoryId] without creating a rule.
class NotificationSortAction extends PendingNotificationAction {
  final String txnId;
  final String categoryId;

  const NotificationSortAction({
    required this.txnId,
    required this.categoryId,
  });
}

/// Undo a prior notification sort using the carried [snapshot].
class NotificationUndoAction extends PendingNotificationAction {
  final NotificationUndoSnapshot snapshot;

  const NotificationUndoAction({required this.snapshot});
}

/// Platform boundary for Android SMS permissions, paged inbox access, and live queue draining.
abstract interface class SmsBridge {
  Future<bool> checkPermission();

  Future<PermissionRequestOutcome> requestPermission();

  Future<bool> openAppSettings();

  /// Returns whether notifications for Wally are currently allowed at OS + channel level.
  Future<bool> checkNotificationPermission();

  /// Requests Android 13+ `POST_NOTIFICATIONS` permission once. Returns `true` if allowed.
  Future<bool> requestNotificationPermission();

  /// Opens Android's notification settings screen for Wally.
  Future<bool> openNotificationSettings();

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

  /// Posts a heads-up notification prompting the user to sort a new send.
  /// With [hideAmounts] it shows neither the amount nor the counterparty.
  Future<void> postToSortNotification({
    required String txnId,
    required String amountFormatted,
    String? counterpartyName,
    bool hideAmounts = false,
    List<NotificationCategoryOption> suggestions = const [],
  });

  /// Replaces a send's notification with `"Sorted as <categoryName>"` and a 10 s Undo button.
  Future<void> postSortedConfirmationNotification({
    required String categoryName,
    required NotificationUndoSnapshot undoSnapshot,
  });

  /// Cancels any active `To sort` notification for [txnId].
  Future<void> cancelToSortNotification(String txnId);

  /// Returns and clears any transaction ID from a tapped To Sort notification.
  Future<String?> consumeInitialSortTxnId();

  /// Returns and clears the notification button action queued for a headless worker.
  Future<PendingNotificationAction?> consumePendingNotificationAction();

  /// Signals completion of the headless notification-sort entrypoint to Kotlin.
  Future<void> completeNotificationAction({
    required bool success,
    bool databaseChanged = false,
    String? txnId,
  });

  /// Emits transaction IDs (or `null` for general updates) when a background worker
  /// writes to the SQLite database while the app is open.
  Stream<String?> get externalDatabaseChanges;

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
