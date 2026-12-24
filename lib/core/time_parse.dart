/// Small natural-language time helpers for reminders ("20m", "in 2 hours", "5pm", "tomorrow 9am").
library;

int _weekdayBit(DateTime d) => 1 << (d.weekday - 1);

DateTime? parseWhen(String raw, {DateTime? now}) {
  final base = now ?? DateTime.now();
  var s = raw.trim().toLowerCase();
  if (s.isEmpty) return null;

  // "in 20 minutes" / "in 2 hours"
  s = s.replaceFirst(RegExp(r'^in\s+'), '');

  // Durations: 20m, 20 min, 2h, 1 hour, 30s, 1d
  final dur = RegExp(r'^(\d+)\s*(s|sec|secs|seconds?|m|min|mins|minutes?|h|hr|hrs|hours?|d|day|days)$')
      .firstMatch(s);
  if (dur != null) {
    final n = int.parse(dur.group(1)!);
    final unit = dur.group(2)!;
    if (unit.startsWith('s')) return base.add(Duration(seconds: n));
    if (unit.startsWith('m')) return base.add(Duration(minutes: n));
    if (unit.startsWith('h')) return base.add(Duration(hours: n));
    return base.add(Duration(days: n));
  }

  var dayOffset = 0;
  if (s.startsWith('tomorrow ')) {
    dayOffset = 1;
    s = s.substring(9).trim();
  } else if (s == 'tonight') {
    s = '8pm';
  }

  // Clock times: 5pm, 5:30 pm, 17:45, 7:30
  final clock = RegExp(r'^(\d{1,2})(?::(\d{2}))?\s*(am|pm)?$').firstMatch(s);
  if (clock != null) {
    var hour = int.parse(clock.group(1)!);
    final minute = int.parse(clock.group(2) ?? '0');
    final ampm = clock.group(3);
    if (minute > 59) return null;
    if (ampm == 'pm' && hour < 12) hour += 12;
    if (ampm == 'am' && hour == 12) hour = 0;
    if (hour > 23) return null;
    var candidate = DateTime(base.year, base.month, base.day + dayOffset, hour, minute);
    if (dayOffset == 0 && !candidate.isAfter(base)) {
      candidate = candidate.add(const Duration(days: 1));
    }
    return candidate;
  }
  return null;
}

/// Days mask helpers: bit 0 = Monday ... bit 6 = Sunday.
int parseDaysMask(List<String>? days) {
  if (days == null || days.isEmpty) return 0x7F;
  final set = <int>{};
  for (final raw in days) {
    final d = raw.trim().toLowerCase();
    if (d == 'daily' || d == 'everyday' || d == 'every day' || d == 'all') return 0x7F;
    if (d == 'weekdays' || d == 'weekday') return 0x1F;
    if (d == 'weekends' || d == 'weekend') return 0x60;
    const map = {
      'mon': 0, 'monday': 0, 'tue': 1, 'tues': 1, 'tuesday': 1,
      'wed': 2, 'weds': 2, 'wednesday': 2, 'thu': 3, 'thur': 3, 'thurs': 3, 'thursday': 3,
      'fri': 4, 'friday': 4, 'sat': 5, 'saturday': 5, 'sun': 6, 'sunday': 6,
    };
    final bit = map[d];
    if (bit != null) set.add(bit);
  }
  if (set.isEmpty) return 0x7F;
  var mask = 0;
  for (final b in set) {
    mask |= 1 << b;
  }
  return mask;
}

String formatDaysLabel(int mask) {
  if (mask == 0) return 'Once';
  if (mask == 0x7F) return 'Every day';
  if (mask == 0x1F) return 'Weekdays';
  if (mask == 0x60) return 'Weekends';
  const names = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  return [for (var i = 0; i < 7; i++) if (mask & (1 << i) != 0) names[i]].join(', ');
}

/// Next DateTime matching an alarm (used for one-off scheduling).
DateTime nextAlarmTime(int hour, int minute, int daysMask, {DateTime? now}) {
  final base = now ?? DateTime.now();
  if (daysMask == 0) {
    var c = DateTime(base.year, base.month, base.day, hour, minute);
    if (!c.isAfter(base)) c = c.add(const Duration(days: 1));
    return c;
  }
  for (var i = 0; i < 8; i++) {
    final d = base.add(Duration(days: i));
    if (daysMask & _weekdayBit(d) == 0) continue;
    final c = DateTime(d.year, d.month, d.day, hour, minute);
    if (c.isAfter(base)) return c;
  }
  return base.add(const Duration(days: 1));
}
