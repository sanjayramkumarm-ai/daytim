import 'dart:io';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/models.dart';
import '../services/data_service.dart';
import '../services/notification_service.dart';
import 'prefs.dart';
import 'inbox.dart';
import 'progress.dart';

class AppState extends ChangeNotifier {
  final DataService svc = DataService();

  List<EventItem> events = [];
  List<TaskItem> tasks = [];
  List<Habit> habits = [];
  List<Countdown> countdowns = [];
  final Map<String, Set<String>> _logs = {};
  String name = '';
  String? avatarUrl;
  bool dark = true;
  bool reminders = true;
  bool loading = false;
  String? error;
  DateTime selectedDay = DateTime.now();
  bool _askedPermission = false;

  bool get signedIn => Supabase.instance.client.auth.currentSession != null;
  String get email => Supabase.instance.client.auth.currentUser?.email ?? '';

  Future<void> init() async {
    try {
      final p = await SharedPreferences.getInstance();
      dark = p.getBool('dark') ?? true;
      reminders = p.getBool('reminders') ?? true;
      notifyListeners();
    } catch (_) {}
    await Prefs.i.load();
    await Inbox.i.load();
    NotificationService.onTaskCompleted = () => load(silent: true);
    Prefs.i.addListener(() {
      notifyListeners();
      _reschedule();
    });
    if (Prefs.i.themeMode == 'system') {
      dark = WidgetsBinding.instance.platformDispatcher.platformBrightness == Brightness.dark;
    }
    notifyListeners();
    Supabase.instance.client.auth.onAuthStateChange.listen((data) {
      if (data.session == null) {
        _clear();
      } else if (data.event == AuthChangeEvent.signedIn) {
        load();
      }
    });
    if (signedIn) load();
  }

  void _clear() {
    events = [];
    tasks = [];
    habits = [];
    countdowns = [];
    _logs.clear();
    name = '';
    avatarUrl = null;
    Inbox.i.clear();
    NotificationService.cancelAll();
    notifyListeners();
  }

  Future<void> load({bool silent = false}) async {
    if (!signedIn) return;
    if (!silent) {
      loading = true;
      notifyListeners();
    }
    try {
      await NotificationService.flushPendingDone();
      events = await svc.events();
      tasks = await svc.tasks();
      habits = await svc.habits();
      countdowns = await svc.countdowns();
      _logs.clear();
      for (final l in await svc.habitLogs()) {
        _logs.putIfAbsent(l['habit_id'], () => {}).add(l['day'].toString().substring(0, 10));
      }
      final p = await svc.profile();
      name = p?['name'] ?? '';
      avatarUrl = p?['avatar_url'];
      error = null;
    } catch (e) {
      error = e.toString();
    }
    loading = false;
    notifyListeners();

    if (reminders && !_askedPermission) {
      _askedPermission = true;
      await NotificationService.requestPermission();
    }
    await _reschedule();
    Progress.refresh(this);
  }

  Future<void> _reschedule() => NotificationService.rescheduleAll(
        enabled: reminders && signedIn,
        events: events,
        tasks: tasks,
        countdowns: countdowns,
        habits: habits,
        habitDone: habitDone,
      );

  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
      await load(silent: true);
    } catch (e) {
      error = e.toString();
      notifyListeners();
    }
  }

  List<EventItem> eventsOn(DateTime d) {
    final list = events.where((e) => e.occursOn(d)).toList();
    list.sort((a, b) => (a.startsAt.hour * 60 + a.startsAt.minute).compareTo(b.startsAt.hour * 60 + b.startsAt.minute));
    return list;
  }

  bool hasEvents(DateTime d) => events.any((e) => e.occursOn(d));

  EventItem? get upNext {
    final now = DateTime.now();
    final list = eventsOn(now).where((e) => e.onDay(now).isAfter(now)).toList();
    return list.isEmpty ? null : list.first;
  }

  int get eventsThisMonth {
    final now = DateTime.now();
    final days = DateUtils.getDaysInMonth(now.year, now.month);
    var n = 0;
    for (var d = 1; d <= days; d++) {
      n += eventsOn(DateTime(now.year, now.month, d)).length;
    }
    return n;
  }

  int get openTasks => tasks.where((t) => !t.done).length;
  bool habitDone(String id, DateTime d) => _logs[id]?.contains(dayKey(d)) ?? false;
  List<Habit> get habitsDueToday => habits.where((h) => !h.paused && h.scheduledOn(DateTime.now())).toList();
  int get habitsDoneToday => habitsDueToday.where((h) => habitDone(h.id, DateTime.now())).length;
  int get habitsToGo => habitsDueToday.length - habitsDoneToday;

  int streak(String habitId) {
    Habit? h;
    for (final x in habits) {
      if (x.id == habitId) h = x;
    }
    final today = dateOnly(DateTime.now());
    var d = today;
    var n = 0;
    for (var i = 0; i < 4000; i++) {
      final scheduled = h == null || h.scheduledOn(d);
      if (scheduled) {
        if (habitDone(habitId, d)) {
          n++;
        } else if (!sameDay(d, today)) {
          break;
        }
      }
      d = d.subtract(const Duration(days: 1));
    }
    return n;
  }

  Map<String, int> get logCountByDay {
    final m = <String, int>{};
    for (final days in _logs.values) {
      for (final d in days) {
        m[d] = (m[d] ?? 0) + 1;
      }
    }
    return m;
  }

  int get totalHabitLogs => _logs.values.fold(0, (a, b) => a + b.length);

  Countdown? get nextCountdown {
    final list = countdowns.where((c) => !c.passed).toList()..sort((a, b) => a.daysLeft.compareTo(b.daysLeft));
    return list.isEmpty ? null : list.first;
  }

  void selectDay(DateTime d) {
    selectedDay = d;
    notifyListeners();
  }

  Future<void> setDark(bool v) async {
    dark = v;
    Prefs.i.setThemeMode(v ? 'dark' : 'light');
    notifyListeners();
    try {
      (await SharedPreferences.getInstance()).setBool('dark', v);
    } catch (_) {}
  }

  Future<void> setReminders(bool v) async {
    reminders = v;
    notifyListeners();
    try {
      (await SharedPreferences.getInstance()).setBool('reminders', v);
    } catch (_) {}
    if (v) await NotificationService.requestPermission();
    await _reschedule();
  }

  Future<void> addEvent({
    required String title,
    required DateTime startsAt,
    required int color,
    String notes = '',
    File? image,
    String repeatRule = 'none',
    int? remindMinutes,
    String alertType = 'both',
  }) =>
      _run(() async {
        final url = image == null ? null : await svc.uploadImage(image, 'event');
        await svc.addEvent(title: title, startsAt: startsAt, color: color, notes: notes, imageUrl: url, repeatRule: repeatRule, remindMinutes: remindMinutes, alertType: alertType);
      });

  Future<void> addTask(String title, String priority, DateTime? due, [int? dueMinutes, String voiceMode = 'tts', String? voiceFile]) =>
      _run(() => svc.addTask(title: title, priority: priority, due: due, dueMinutes: dueMinutes, voiceMode: voiceMode, voiceFile: voiceFile));
  Future<void> addHabit(String title, {String description = '', String repeatDays = '1,2,3,4,5,6,7', int? remindTime}) =>
      _run(() => svc.addHabit(title, description: description, repeatDays: repeatDays, remindTime: remindTime));
  Future<void> addCountdown(String title, DateTime date, String note, bool yearly) =>
      _run(() => svc.addCountdown(title: title, date: date, note: note, repeatYearly: yearly));

  Future<void> updateEvent(
    String id, {
    required String title,
    required DateTime startsAt,
    required int color,
    String notes = '',
    File? image,
    String? existingImageUrl,
    String repeatRule = 'none',
    int? remindMinutes,
    String alertType = 'both',
  }) =>
      _run(() async {
        final url = image == null ? existingImageUrl : await svc.uploadImage(image, 'event');
        await svc.updateEvent(id, title: title, startsAt: startsAt, color: color, notes: notes, imageUrl: url, repeatRule: repeatRule, remindMinutes: remindMinutes, alertType: alertType);
      });

  Future<void> updateTask(String id, String title, String priority, DateTime? due, [int? dueMinutes, String voiceMode = 'tts', String? voiceFile]) =>
      _run(() => svc.updateTask(id, title: title, priority: priority, due: due, dueMinutes: dueMinutes, voiceMode: voiceMode, voiceFile: voiceFile));
  Future<void> patchHabit(String id, Map<String, dynamic> data) => _run(() => svc.patchHabit(id, data));

  Future<void> updateHabit(String id, String title, {String description = '', String repeatDays = '1,2,3,4,5,6,7', int? remindTime}) =>
      _run(() => svc.updateHabit(id, title, description: description, repeatDays: repeatDays, remindTime: remindTime));
  Future<void> updateCountdown(String id, String title, DateTime date, String note, bool yearly) =>
      _run(() => svc.updateCountdown(id, title: title, date: date, note: note, repeatYearly: yearly));

  Future<void> toggleTask(TaskItem t) => _run(() => svc.setTaskDone(t.id, !t.done));
  Future<void> toggleHabit(Habit h) => _run(() => svc.setHabitDone(h.id, DateTime.now(), !habitDone(h.id, DateTime.now())));

  Future<void> deleteEvent(String id) => _run(() => svc.delete('events', id));
  Future<void> deleteTask(String id) => _run(() => svc.delete('tasks', id));
  Future<void> deleteHabit(String id) => _run(() => svc.delete('habits', id));
  Future<void> deleteCountdown(String id) => _run(() => svc.delete('countdowns', id));

  Future<void> saveName(String n) => _run(() => svc.saveProfile(name: n));
  Future<void> uploadAvatar(File f) => _run(() async {
        final url = await svc.uploadImage(f, 'avatar');
        await svc.saveProfile(avatarUrl: url);
      });

  Future<void> signOut() => Supabase.instance.client.auth.signOut();
}