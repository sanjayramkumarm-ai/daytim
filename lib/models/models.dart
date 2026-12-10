import 'package:intl/intl.dart';

String dayKey(DateTime d) => DateFormat('yyyy-MM-dd').format(d);
bool sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;
DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

class EventItem {
  final String id, title, notes;
  final DateTime startsAt;
  final int color;
  final String? imageUrl;
  EventItem({required this.id, required this.title, required this.startsAt, required this.color, this.notes = '', this.imageUrl});
  factory EventItem.fromMap(Map<String, dynamic> m) => EventItem(
        id: m['id'],
        title: m['title'],
        startsAt: DateTime.parse(m['starts_at']).toLocal(),
        color: (m['color'] as num?)?.toInt() ?? 0xFFE8501F,
        notes: m['notes'] ?? '',
        imageUrl: m['image_url'],
      );
}

class TaskItem {
  final String id, title, priority;
  final DateTime? due;
  final bool done;
  TaskItem({required this.id, required this.title, required this.priority, this.due, required this.done});
  factory TaskItem.fromMap(Map<String, dynamic> m) => TaskItem(
        id: m['id'],
        title: m['title'],
        priority: m['priority'] ?? 'medium',
        due: m['due'] == null ? null : DateTime.parse(m['due']),
        done: m['done'] ?? false,
      );
}

class Habit {
  final String id, title;
  Habit({required this.id, required this.title});
  factory Habit.fromMap(Map<String, dynamic> m) => Habit(id: m['id'], title: m['title']);
}

class Countdown {
  final String id, title, note;
  final DateTime date;
  final bool repeatYearly;
  Countdown({required this.id, required this.title, required this.date, this.note = '', this.repeatYearly = false});
  factory Countdown.fromMap(Map<String, dynamic> m) => Countdown(
        id: m['id'],
        title: m['title'],
        date: DateTime.parse(m['date']),
        note: m['note'] ?? '',
        repeatYearly: m['repeat_yearly'] ?? false,
      );

  /// The date this countdown is counting down to (rolls to next year for yearly ones).
  DateTime get target {
    final today = dateOnly(DateTime.now());
    var t = dateOnly(date);
    if (repeatYearly) {
      t = DateTime(today.year, date.month, date.day);
      if (t.isBefore(today)) t = DateTime(today.year + 1, date.month, date.day);
    }
    return t;
  }

  int get daysLeft => target.difference(dateOnly(DateTime.now())).inDays;
  bool get passed => daysLeft < 0;
}
