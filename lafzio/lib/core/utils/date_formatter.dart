/// Formatting helpers for chat timestamps and call durations.
class DateFormatter {
  DateFormatter._();

  static String chatTime(DateTime dt) {
    final local = dt.toLocal();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final date = DateTime(local.year, local.month, local.day);
    final diff = today.difference(date).inDays;

    if (diff == 0) {
      final hour12 = local.hour % 12 == 0 ? 12 : local.hour % 12;
      final min = local.minute.toString().padLeft(2, '0');
      final ampm = local.hour >= 12 ? 'pm' : 'am';
      return '$hour12:$min $ampm';
    }
    if (diff == 1) return 'Yesterday';
    const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    if (diff < 7) return weekdays[local.weekday - 1];
    return '${local.day}/${local.month}/${local.year}';
  }

  static String duration(Duration d) {
    final mins = d.inMinutes.toString().padLeft(2, '0');
    final secs = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }
}
