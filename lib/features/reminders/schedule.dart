/// Pure reminder arithmetic (no plugins), so it can be unit tested.
class Reminder {
  const Reminder({
    required this.id,
    required this.kind,
    required this.times,
    required this.anchor,
    required this.start,
    this.end,
    this.weekdays = const {},
    this.intervalDays = 1,
  });

  /// Builds from a medication_reminders row joined with its medication dates.
  factory Reminder.fromRecord(Map<String, Object?> r) => Reminder(
        id: r['id'] as int,
        kind: r['kind'] as String,
        times: (r['times'] as String).split(','),
        weekdays: ((r['weekdays'] as String?) ?? '').split(',').map(int.tryParse).whereType<int>().toSet(),
        intervalDays: (r['interval_days'] as int?) ?? 1,
        anchor: DateTime.parse(r['anchor_date'] as String),
        start: DateTime.parse(r['start_date'] as String),
        end: r['end_date'] == null ? null : DateTime.parse(r['end_date'] as String),
      );

  final int id;

  /// daily, weekly or interval (every N days from [anchor]).
  final String kind;

  /// "HH:mm" values.
  final List<String> times;

  /// DateTime.monday (1) to DateTime.sunday (7).
  final Set<int> weekdays;
  final int intervalDays;
  final DateTime anchor, start;
  final DateTime? end;

  bool dueOn(DateTime day) {
    final d = DateTime.utc(day.year, day.month, day.day);
    DateTime utc(DateTime x) => DateTime.utc(x.year, x.month, x.day);
    if (d.isBefore(utc(start)) || (end != null && d.isAfter(utc(end!)))) return false;
    return switch (kind) {
      'weekly' => weekdays.contains(day.weekday),
      'interval' => d.difference(utc(anchor)).inDays % intervalDays == 0,
      _ => true,
    };
  }

  /// Occurrences strictly after [from], oldest first.
  List<DateTime> next(DateTime from, {int limit = 10, int horizonDays = 60}) {
    final result = <DateTime>[];
    final sorted = [...times]..sort();
    for (var i = 0; i <= horizonDays && result.length < limit; i++) {
      // Calendar arithmetic, not +24h: Egypt observes daylight saving time.
      final day = DateTime(from.year, from.month, from.day + i);
      if (!dueOn(day)) continue;
      for (final t in sorted) {
        final parts = t.split(':');
        final at = DateTime(day.year, day.month, day.day, int.parse(parts[0]), int.parse(parts[1]));
        if (at.isAfter(from) && result.length < limit) result.add(at);
      }
    }
    return result;
  }

  /// True when Android can repeat it forever without the app being reopened.
  bool repeatsForever(DateTime now) =>
      kind != 'interval' && end == null && !start.isAfter(DateTime(now.year, now.month, now.day));
}
