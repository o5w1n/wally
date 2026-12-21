import 'dart:async';

import 'package:wally_mobile/ingest/sms_bridge.dart';

/// Shared no-op [SmsBridge] for widget tests, with hooks for failure paths.
class FakeSmsBridge implements SmsBridge {
  Object? shareFileError;
  final List<String> sharedFilePaths = [];
  bool notificationsAllowed = true;
  bool nextNotificationPermissionResult = true;
  int checkNotificationPermissionCalls = 0;
  int requestNotificationPermissionCalls = 0;
  int openNotificationSettingsCalls = 0;
  final List<String> cancelledNotifications = [];
  final StreamController<String?> _externalDbChanges =
      StreamController<String?>.broadcast();

  void emitExternalDatabaseChange([String? txnId]) {
    _externalDbChanges.add(txnId);
  }

  Future<void> dispose() => _externalDbChanges.close();

  @override
  Future<bool> checkPermission() async => true;

  @override
  Future<PermissionRequestOutcome> requestPermission() async =>
      PermissionRequestOutcome.granted;

  @override
  Future<bool> openAppSettings() async => true;

  @override
  Future<bool> checkNotificationPermission() async {
    checkNotificationPermissionCalls += 1;
    return notificationsAllowed;
  }

  @override
  Future<bool> requestNotificationPermission() async {
    requestNotificationPermissionCalls += 1;
    notificationsAllowed = nextNotificationPermissionResult;
    return notificationsAllowed;
  }

  @override
  Future<bool> openNotificationSettings() async {
    openNotificationSettingsCalls += 1;
    return true;
  }

  @override
  Future<int> openInboxCursor({
    required List<String> senders,
    int? sinceUtcMs,
  }) async =>
      0;

  @override
  Future<List<InboxSmsRecord>> nextInboxPage({int pageSize = 200}) async =>
      const [];

  @override
  Future<void> closeInboxCursor() async {}

  @override
  Future<List<PendingSmsRecord>> stagePendingSms() async => const [];

  @override
  Future<void> ackPendingSms() async {}

  @override
  Future<void> scheduleDailyCatchUp() async {}

  @override
  Future<void> postToSortNotification({
    required String txnId,
    required String amountFormatted,
    String? counterpartyName,
    bool hideAmounts = false,
    List<NotificationCategoryOption> suggestions = const [],
  }) async {}

  @override
  Future<void> postSortedConfirmationNotification({
    required String categoryName,
    required NotificationUndoSnapshot undoSnapshot,
  }) async {}

  @override
  Future<void> cancelToSortNotification(String txnId) async {
    cancelledNotifications.add(txnId);
  }

  @override
  Future<String?> consumeInitialSortTxnId() async => null;

  @override
  Future<PendingNotificationAction?> consumePendingNotificationAction() async =>
      null;

  @override
  Future<void> completeNotificationAction({
    required bool success,
    bool databaseChanged = false,
    String? txnId,
  }) async {}

  @override
  Stream<String?> get externalDatabaseChanges => _externalDbChanges.stream;

  @override
  Future<void> shareText({required String text, String? subject}) async {}

  @override
  Future<void> shareFile({
    required String filePath,
    required String mimeType,
    String? subject,
  }) async {
    final error = shareFileError;
    if (error != null) throw error;
    sharedFilePaths.add(filePath);
  }

  @override
  Future<void> clearPendingSmsQueue() async {}

  @override
  Future<bool> canAuthenticateBiometric() async => false;

  @override
  Future<bool> authenticateBiometric({required String reason}) async => false;

  @override
  Future<void> setScreenSecure({required bool secure}) async {}

  @override
  Future<void> completeLiveDrain({required bool success}) async {}
}
