import 'dart:io';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/models.dart';
import '../services/data_service.dart';

class AppState extends ChangeNotifier {
  final DataService svc = DataService();

  List<EventItem> events = [];
  List<TaskItem> tasks = [];
  List<Habit> habits = [];
  List<Countdown> countdowns = [];
  final Map<String, Set<String>> _logs = {}; // habitId -> set of yyyy-MM-dd
  String name = '';
  String? avatarUrl;
  bool dark = true;
  bool reminders = true;
  bool loading = false;
  String? error;
  DateTime selectedDay = DateTime.now();

  bool get signedIn => Supabase.instance.client.auth.currentSession != null;
  String get email => Supabase.instance.client.auth.currentUser?.email ?? '';

  void init() {
    Supabase.instance.client.auth.onAuthStateChange.listen((data) {
      if (data.session != null) {
        load();
      } else {
        _clear();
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
    notifyListeners();
  }

  Future<void> load({bool silent = false}) async {
    if (!signedIn) return;
    if (!silent) {
      loading = true;
      notifyListeners();
    }
    try {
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
  }

  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
      await load(silent: true);
    } catch (e) {
      error = e.toString();
      notifyListeners();
    }
  }

  // ---- derived data ----
  List<EventItem> eventsOn(DateTime d) => events.where((e) => sameDay(e.startsAt, d)).toList();
  bool hasEvents(DateTime d) => events.any((e) => sameDay(e.startsAt, d));
  EventItem? get upNext {
    final now = DateTime.now();
    final list = events.where((e) => sameDay(e.startsAt, now) && e.startsAt.isAfter(now)).toList();
    return list.isEmpty ? null : list.first;
  }

  int get openTasks => tasks.where((t) => !t.done).length;
  bool habitDone(String id, DateTime d) => _logs[id]?.contains(dayKey(d)) ?? false;
  int get habitsDoneToday => habits.where((h) => habitDone(h.id, DateTime.now())).length;
  int get habitsToGo => habits.length - habitsDoneToday;

  int streak(String habitId) {
    var d = dateOnly(DateTime.now());
    if (!habitDone(habitId, d)) d = d.subtract(const Duration(days: 1));
    var n = 0;
    while (habitDone(habitId, d)) {
      n++;
      d = d.subtract(const Duration(days: 1));
    }
    return n;
  }

  Countdown? get nextCountdown {
    final list = countdowns.where((c) => !c.passed).toList()..sort((a, b) => a.daysLeft.compareTo(b.daysLeft));
    return list.isEmpty ? null : list.first;
  }

  // ---- UI state ----
  void selectDay(DateTime d) {
    selectedDay = d;
    notifyListeners();
  }

  void setDark(bool v) {
    dark = v;
    notifyListeners();
  }

  void setReminders(bool v) {
    reminders = v;
    notifyListeners();
  }

  // ---- actions ----
  Future<void> addEvent({required String title, required DateTime startsAt, required int color, String notes = '', File? image}) =>
      _run(() async {
        final url = image == null ? null : await svc.uploadImage(image, 'event');
        await svc.addEvent(title: title, startsAt: startsAt, color: color, notes: notes, imageUrl: url);
      });

  Future<void> addTask(String title, String priority, DateTime? due) => _run(() => svc.addTask(title: title, priority: priority, due: due));
  Future<void> addHabit(String title) => _run(() => svc.addHabit(title));
  Future<void> addCountdown(String title, DateTime date, String note, bool yearly) =>
      _run(() => svc.addCountdown(title: title, date: date, note: note, repeatYearly: yearly));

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
