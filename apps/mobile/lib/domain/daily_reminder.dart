/// Where tapping the daily reminder goes (§6.6).
enum ReminderTarget {
  toSort('to_sort'),
  quickLog('quick_log');

  const ReminderTarget(this.id);

  /// The name that travels through the Android notification.
  final String id;

  static ReminderTarget? fromId(String? id) {
    for (final target in values) {
      if (target.id == id) return target;
    }
    return null;
  }
}

/// Today's reminder. It shows on the lock screen, so it never holds a name or
/// an amount (NFR-SC-06), and it may arrive late, so it never mentions a time.
class DailyReminder {
  factory DailyReminder.forQueue(int toSortCount) {
    if (toSortCount <= 0) {
      return const DailyReminder._(
        'Spent any cash today?',
        ReminderTarget.quickLog,
      );
    }
    return DailyReminder._(
      '$toSortCount ${toSortCount == 1 ? 'send' : 'sends'} to sort',
      ReminderTarget.toSort,
    );
  }

  const DailyReminder._(this.title, this.target);

  final String title;
  final ReminderTarget target;
}
