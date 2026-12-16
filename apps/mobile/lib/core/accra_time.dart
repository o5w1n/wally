/// Formats UTC epoch milliseconds in `Africa/Accra` (UTC+0, no DST).
abstract final class AccraTime {
  static const List<String> _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  static const List<String> _weekdays = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  /// Returns [utcMs] formatted as `yyyy-MM-dd HH:mm` in UTC+0.
  static String formatDateTime(int utcMs) {
    final dt = DateTime.fromMillisecondsSinceEpoch(utcMs, isUtc: true);
    final year = dt.year.toString().padLeft(4, '0');
    final month = dt.month.toString().padLeft(2, '0');
    final day = dt.day.toString().padLeft(2, '0');
    final hour = dt.hour.toString().padLeft(2, '0');
    final minute = dt.minute.toString().padLeft(2, '0');
    return '$year-$month-$day $hour:$minute';
  }

  /// Returns [utcMs] formatted as `HH:mm` in UTC+0.
  static String formatTime(int utcMs) {
    final dt = DateTime.fromMillisecondsSinceEpoch(utcMs, isUtc: true);
    final hour = dt.hour.toString().padLeft(2, '0');
    final minute = dt.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  /// Returns [utcMs] formatted as `11 Dec 2026` in UTC+0.
  static String formatShortDate(int utcMs) {
    final dt = DateTime.fromMillisecondsSinceEpoch(utcMs, isUtc: true);
    return '${dt.day} ${_months[dt.month - 1]} ${dt.year}';
  }

  /// Returns [utcMs] formatted as `11 Dec 2026 at 14:30` in UTC+0.
  static String formatReadableDateTime(int utcMs) {
    return '${formatShortDate(utcMs)} at ${formatTime(utcMs)}';
  }

  /// Returns a human label (`Today`, `Yesterday`, or `Fri, 11 Dec`) in Accra time.
  static String formatDayHeader(int utcMs, {DateTime? nowUtc}) {
    final dt = DateTime.fromMillisecondsSinceEpoch(utcMs, isUtc: true);
    final dayStart = DateTime.utc(dt.year, dt.month, dt.day);
    final now = (nowUtc ?? DateTime.now()).toUtc();
    final todayStart = DateTime.utc(now.year, now.month, now.day);
    final diffDays = todayStart.difference(dayStart).inDays;
    if (diffDays == 0) return 'Today';
    if (diffDays == 1) return 'Yesterday';
    final weekday = _weekdays[dt.weekday - 1];
    final month = _months[dt.month - 1];
    if (dt.year == now.year) {
      return '$weekday, ${dt.day} $month';
    }
    return '$weekday, ${dt.day} $month ${dt.year}';
  }

  /// Returns `Today at 14:30`, `Yesterday at 14:30`, or `11 Dec at 14:30`.
  static String formatRelativeDateTime(int utcMs, {DateTime? nowUtc}) {
    final dt = DateTime.fromMillisecondsSinceEpoch(utcMs, isUtc: true);
    final dayStart = DateTime.utc(dt.year, dt.month, dt.day);
    final now = (nowUtc ?? DateTime.now()).toUtc();
    final todayStart = DateTime.utc(now.year, now.month, now.day);
    final diffDays = todayStart.difference(dayStart).inDays;
    final time = formatTime(utcMs);
    if (diffDays == 0) return 'today at $time';
    if (diffDays == 1) return 'yesterday at $time';
    return '${dt.day} ${_months[dt.month - 1]} at $time';
  }

  /// Returns the UTC midnight key (`yyyy-MM-dd`) for grouping transactions by Accra day.
  static String accraDayKey(int utcMs) {
    final dt = DateTime.fromMillisecondsSinceEpoch(utcMs, isUtc: true);
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }
}
