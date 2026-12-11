/// Formats UTC epoch milliseconds in `Africa/Accra` (UTC+0, no DST).
abstract final class AccraTime {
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
}
