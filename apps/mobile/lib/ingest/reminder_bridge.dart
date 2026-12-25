import 'package:flutter/services.dart';

import '../domain/daily_reminder.dart';
import 'method_channel_sms_bridge.dart';

/// Platform boundary for the daily reminder (§6.6). Android schedules and
/// posts it; Dart decides what it says.
abstract interface class ReminderBridge {
  /// Books one reminder a day at [minuteOfDay] (Accra time), or turns it off
  /// and clears any on screen when null. Safe to repeat.
  Future<void> setDailyReminder(int? minuteOfDay);

  /// Whether Android would show the reminder, by app and by its own channel.
  Future<bool> isAllowed();

  /// Returns and clears the destination of a tapped reminder.
  Future<ReminderTarget?> consumeTarget();

  /// Hands today's reminder to the waiting worker, or null for none.
  Future<void> complete(DailyReminder? reminder);
}

/// [ReminderBridge] over the channel `SmsBridgePlugin` serves.
class MethodChannelReminderBridge implements ReminderBridge {
  const MethodChannelReminderBridge();

  static const MethodChannel _channel = MethodChannel(smsBridgeChannelName);

  @override
  Future<void> setDailyReminder(int? minuteOfDay) => _channel
      .invokeMethod<void>('setDailyReminder', {'minuteOfDay': minuteOfDay});

  @override
  Future<bool> isAllowed() async =>
      await _channel.invokeMethod<bool>('checkDailyReminderAllowed') ?? false;

  @override
  Future<ReminderTarget?> consumeTarget() async => ReminderTarget.fromId(
    await _channel.invokeMethod<String>('consumeReminderTarget'),
  );

  @override
  Future<void> complete(DailyReminder? reminder) =>
      _channel.invokeMethod<void>('completeDailyReminder', {
        'title': reminder?.title,
        'target': reminder?.target.id,
      });
}
