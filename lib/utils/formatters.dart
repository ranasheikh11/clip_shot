import 'package:intl/intl.dart';

abstract final class Formatters {
  /// "Good morning" / "Good afternoon" / "Good evening".
  static String greeting([DateTime? now]) {
    final h = (now ?? DateTime.now()).hour;
    if (h < 5) return 'Burning the midnight oil';
    if (h < 12) return 'Good morning';
    if (h < 17) return 'Good afternoon';
    return 'Good evening';
  }

  /// "Just now", "5 min ago", "Today, 3:42 PM", "Yesterday, 9:10 AM", "Mar 4".
  static String friendlyTime(DateTime t, [DateTime? now]) {
    now ??= DateTime.now();
    final diff = now.difference(t);
    if (diff.inSeconds < 45) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(t.year, t.month, t.day);
    final days = today.difference(day).inDays;
    final time = DateFormat.jm().format(t);
    if (days == 0) return 'Today, $time';
    if (days == 1) return 'Yesterday, $time';
    if (t.year == now.year) return DateFormat('MMM d').format(t);
    return DateFormat('MMM d, y').format(t);
  }

  /// Section header for history grouping.
  static String groupLabel(DateTime t, [DateTime? now]) {
    now ??= DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(t.year, t.month, t.day);
    final days = today.difference(day).inDays;
    if (days <= 0) return 'Today';
    if (days == 1) return 'Yesterday';
    if (days < 7) return 'This week';
    if (t.year == now.year && t.month == now.month) return 'Earlier this month';
    return DateFormat('MMMM y').format(t);
  }

  /// "ClipShot 2026-12-21 at 14.03.png"
  static String fileName([DateTime? now]) {
    final t = now ?? DateTime.now();
    return 'ClipShot ${DateFormat('yyyy-MM-dd').format(t)} at ${DateFormat('HH.mm.ss').format(t)}.png';
  }

  static String plural(int n, String one, [String? many]) =>
      '$n ${n == 1 ? one : (many ?? '${one}s')}';
}
