import 'package:flutter/widgets.dart';

import '../core/logger.dart';
import '../data/db/wally_database.dart';
import '../domain/daily_reminder.dart';
import 'reminder_bridge.dart';

/// Headless entrypoint run by Android's `DailyReminderWorker` (§6.6).
@pragma('vm:entry-point')
Future<void> dailyReminderEntrypoint() async {
  WidgetsFlutterBinding.ensureInitialized();
  final db = WallyDatabase.open();
  DailyReminder? reminder;
  try {
    reminder = await loadDailyReminder(db);
  } catch (error) {
    WallyLogger.warn('daily_reminder', 'fatal type=${error.runtimeType}');
  } finally {
    await db.close();
    try {
      await const MethodChannelReminderBridge().complete(reminder);
    } catch (_) {
      // Host engine may already be tearing down after timeout.
    }
  }
}

/// Today's reminder, or null when it is off or setup isn't finished.
Future<DailyReminder?> loadDailyReminder(WallyDatabase db) async {
  final state = await db.appStateDao.getState();
  if (!state.onboardingDone || !state.dailyReminderEnabled) return null;
  return DailyReminder.forQueue(
    await db.transactionDao.watchCountInNotSortedYet().first,
  );
}
