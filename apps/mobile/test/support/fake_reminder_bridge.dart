import 'package:wally_mobile/domain/daily_reminder.dart';
import 'package:wally_mobile/ingest/reminder_bridge.dart';

/// Records what the app asks Android to do about the daily reminder.
class FakeReminderBridge implements ReminderBridge {
  /// Every time sent to Android, null meaning off.
  final List<int?> scheduled = [];
  bool allowed = true;
  bool failToSchedule = false;
  ReminderTarget? tappedTarget;

  @override
  Future<void> setDailyReminder(int? minuteOfDay) async {
    if (failToSchedule) throw StateError('scheduling failed');
    scheduled.add(minuteOfDay);
  }

  @override
  Future<bool> isAllowed() async => allowed;

  @override
  Future<ReminderTarget?> consumeTarget() async {
    final target = tappedTarget;
    tappedTarget = null;
    return target;
  }

  @override
  Future<void> complete(DailyReminder? reminder) async {}
}
