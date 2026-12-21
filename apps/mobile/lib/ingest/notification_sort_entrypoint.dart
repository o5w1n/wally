import 'package:flutter/widgets.dart';

import '../core/logger.dart';
import '../data/db/default_categories.dart';
import '../data/db/wally_database.dart';
import '../domain/sort_service.dart';
import 'method_channel_sms_bridge.dart';
import 'sms_bridge.dart';

/// Headless background entrypoint invoked by Android `NotificationSortWorker`
/// when the user taps a category or Undo button inside a heads-up `To sort`
/// notification (FR-12b, NFR-OP-04, §6.3.1).
@pragma('vm:entry-point')
Future<void> notificationSortEntrypoint() async {
  WidgetsFlutterBinding.ensureInitialized();
  final bridge = const MethodChannelSmsBridge();
  final db = WallyDatabase.open();
  var success = false;
  var databaseChanged = false;
  String? txnId;
  try {
    final result = await runHeadlessNotificationAction(
      db: db,
      bridge: bridge,
    );
    success = result.success;
    databaseChanged = result.databaseChanged;
    txnId = result.txnId;
  } catch (error) {
    WallyLogger.warn('notif_sort', 'fatal type=${error.runtimeType}');
    success = false;
  } finally {
    await db.close();
    try {
      await bridge.completeNotificationAction(
        success: success,
        databaseChanged: databaseChanged,
        txnId: txnId,
      );
    } catch (_) {
      // Host engine may already be tearing down after timeout.
    }
  }
}

/// Testable core of [notificationSortEntrypoint].
Future<({bool success, bool databaseChanged, String? txnId})>
    runHeadlessNotificationAction({
  required WallyDatabase db,
  required SmsBridge bridge,
  SortService? sortService,
}) async {
  final action = await bridge.consumePendingNotificationAction();
  if (action == null) {
    return (success: true, databaseChanged: false, txnId: null);
  }

  final service = sortService ?? SortService(db);

  switch (action) {
    case NotificationSortAction(:final txnId, :final categoryId):
      final txn = await db.transactionDao.findById(txnId);
      if (txn == null ||
          txn.deletedAt != null ||
          txn.userEdited ||
          txn.categoryId != DefaultCategoryIds.notSortedYet) {
        await bridge.cancelToSortNotification(txnId);
        return (success: true, databaseChanged: false, txnId: txnId);
      }

      final categories = await db.categoryDao.listActiveCategories();
      Category? target;
      for (final cat in categories) {
        if (cat.id == categoryId) {
          target = cat;
          break;
        }
      }
      if (target == null) {
        await bridge.cancelToSortNotification(txnId);
        return (success: true, databaseChanged: false, txnId: txnId);
      }

      final token = await service.sort(txnId, target.id, saveRule: false);
      await db.appStateDao.setNotificationSortUsed(true);

      final snap = token.snapshots.single;
      await bridge.postSortedConfirmationNotification(
        categoryName: target.name,
        undoSnapshot: NotificationUndoSnapshot(
          txnId: snap.id,
          priorCategoryId: snap.priorCategoryId,
          priorUserEdited: snap.priorUserEdited,
          priorEditedAt: snap.priorEditedAt,
          priorUpdatedAt: snap.priorUpdatedAt,
          expectedUpdatedAt: snap.expectedUpdatedAt,
        ),
      );
      return (success: true, databaseChanged: true, txnId: txnId);

    case NotificationUndoAction(:final snapshot):
      final token = SortUndoToken(
        snapshots: [
          PriorTxnSnapshot(
            id: snapshot.txnId,
            priorCategoryId: snapshot.priorCategoryId,
            priorUserEdited: snapshot.priorUserEdited,
            priorEditedAt: snapshot.priorEditedAt,
            priorUpdatedAt: snapshot.priorUpdatedAt,
            expectedUpdatedAt: snapshot.expectedUpdatedAt,
          ),
        ],
      );
      final result = await service.undo(token);
      await bridge.cancelToSortNotification(snapshot.txnId);
      return (
        success: true,
        databaseChanged: result == UndoResult.applied,
        txnId: snapshot.txnId,
      );
  }
}
