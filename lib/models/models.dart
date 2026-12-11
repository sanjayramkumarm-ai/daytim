import 'package:intl/intl.dart';

String dayKey(DateTime d) => DateFormat('yyyy-MM-dd').format(d);
bool sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;
DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

const repeatRules = ['none', 'daily', 'weekly', 'monthly', 'yearly'];

class EventItem {
  final String id, title, notes;
  final DateTime startsAt;
  final int color;
  final String? imageUrl;
  final String repeatRule;
  final String alertType;
  final int? remindMinutes;
  EventItem({
    required this.id,
    required this.title,
    required this.startsAt,
    required this.color,
    this.notes = '',
    this.imageUrl,
    this.repeatRule = 'none',
    this.remindMinutes,
    this.alertType = 'both',
  });

  factory EventItem.fromMap(Map<String, dynamic> m) => EventItem(
        id: m['id'],
        title: m['title'],
        startsAt: DateTime.parse(m['starts_at']).toLocal(),
        color: (m['color'] as num?)?.toInt() ?? 0xFFE8501F,
        notes: m['notes'] ?? '',
        imageUrl: m['image_url'],
        repeatRule: m['repeat_rule'] ?? 'none',
        remindMinutes: (m['remind_minutes'] as num?)?.toInt(),
        alertType: m['alert_type'] ?? 'both',
      );

  bool get repeats => repeatRule != 'none';

  bool occursOn(DateTime d) {
    final day = DateTime.utc(d.year, d.month, d.day);
    final start = DateTime.utc(startsAt.year, startsAt.month, startsAt.day);
    if (day.isBefore(start)) return false;
    switch (repeatRule) {
      case 'daily':
        return true;
      case 'weekly':
        return day.difference(start).inDays % 7 == 0;
      case 'monthly':
        return day.day == start.day;
      case 'yearly':
        return day.month == start.month && day.day == start.day;
      default:
        return day == start;
    }
  }

  DateTime onDay(DateTime d) => DateTime(d.year, d.month, d.day, startsAt.hour, startsAt.minute);
}

class TaskItem {
  final String id, title, priority;
  final DateTime? due;
  final int? dueMinutes;
  final String voiceMode;
  final String? voiceFile;
  final bool done;
  TaskItem({required this.id, required this.title, required this.priority, this.due, this.dueMinutes, this.voiceMode = 'tts', this.voiceFile, required this.done});
  factory TaskItem.fromMap(Map<String, dynamic> m) => TaskItem(
        id: m['id'],
        title: m['title'],
        priority: m['priority'] ?? 'medium',
        due: m['due'] == null ? null : DateTime.parse(m['due']),
        dueMinutes: (m['due_minutes'] as num?)?.toInt(),
        voiceMode: m['voice_mode'] ?? 'tts',
        voiceFile: m['voice_file'],
        done: m['done'] ?? false,
      );
  bool get overdue => !done && due != null && due!.isBefore(dateOnly(DateTime.now()));
}

class Habit {
  final String id, title, description;
  final List<int> days; // 1 = Monday ... 7 = Sunday
  final int? remindTime; // minutes after midnight, null = no reminder
  final bool paused;
  final String voiceMode; // none | tts | rec
  final String? voiceFile;
  Habit({
    required this.id,
    required this.title,
    this.description = '',
    this.days = const [1, 2, 3, 4, 5, 6, 7],
    this.remindTime,
    this.paused = false,
    this.voiceMode = 'none',
    this.voiceFile,
  });

  factory Habit.fromMap(Map<String, dynamic> m) {
    final raw = (m['repeat_days'] as String?) ?? '1,2,3,4,5,6,7';
    var days = raw.split(',').map((e) => int.tryParse(e.trim())).whereType<int>().where((d) => d >= 1 && d <= 7).toList()..sort();
    if (days.isEmpty) days = [1, 2, 3, 4, 5, 6, 7];
    return Habit(
      id: m['id'],
      title: m['title'],
      description: (m['description'] as String?) ?? '',
      days: days,
      remindTime: (m['remind_time'] as num?)?.toInt(),
      paused: (m['paused'] as bool?) ?? false,
      voiceMode: (m['voice_mode'] as String?) ?? 'none',
      voiceFile: m['voice_file'] as String?,
    );
  }

  bool scheduledOn(DateTime d) => days.contains(d.weekday);

  String get repeatLabel {
    if (days.length == 7) return 'Daily';
    if (days.length == 5 && !days.contains(6) && !days.contains(7)) return 'Mon\u2013Fri';
    if (days.length == 2 && days.contains(6) && days.contains(7)) return 'Weekends';
    const n = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return days.map((d) => n[d - 1]).join(', ');
  }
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