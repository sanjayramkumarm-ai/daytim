import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:intl/intl.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import '../models/models.dart';

class NotificationService {
  static final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;

  static const NotificationDetails _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'daytim_reminders',
      'Reminders',
      channelDescription: 'Event, task and countdown reminders',
      importance: Importance.high,
      priority: Priority.high,
    ),
  );

  static AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  static Future<void> init() async {
    if (_ready) return;
    try {
      tzdata.initializeTimeZones();
      const android = AndroidInitializationSettings('@mipmap/ic_launcher');
      await _plugin.initialize(const InitializationSettings(android: android));
      _ready = true;
    } catch (e) {
      debugPrint('Notification init failed: $e');
    }
  }

  static Future<bool> requestPermission() async {
    await init();
    final a = _android;
    if (a == null) return false;
    try {
      final ok = await a.requestNotificationsPermission() ?? false;
      final canExact = await a.canScheduleExactNotifications() ?? false;
      if (!canExact) await a.requestExactAlarmsPermission();
      return ok;
    } catch (e) {
      debugPrint('Permission request failed: $e');
      return false;
    }
  }

  static Future<void> cancelAll() async {
    await init();
    try {
      await _plugin.cancelAll();
    } catch (e) {
      debugPrint('cancelAll failed: $e');
    }
  }

  static Future<AndroidScheduleMode> _mode() async {
    final exact = await _android?.canScheduleExactNotifications() ?? false;
    return exact ? AndroidScheduleMode.exactAllowWhileIdle : AndroidScheduleMode.inexactAllowWhileIdle;
  }

  static Future<void> _at(int id, String title, String body, DateTime when, AndroidScheduleMode mode) {
    return _plugin.zonedSchedule(
      id,
      title,
      body,
      tz.TZDateTime.from(when, tz.UTC),
      _details,
      androidScheduleMode: mode,
    );
  }

  static Future<void> testIn(int seconds) async {
    await init();
    try {
      await _at(9999, 'DayTim', 'Reminders are working \u{1F389}', DateTime.now().add(Duration(seconds: seconds)), await _mode());
    } catch (e) {
      debugPrint('Test reminder failed: $e');
    }
  }

  static String _remindText(int minutes) {
    if (minutes == 0) return 'Starting now';
    if (minutes < 60) return 'In $minutes minutes';
    if (minutes < 1440) return 'In ${minutes ~/ 60} hour${minutes >= 120 ? 's' : ''}';
    return 'Tomorrow';
  }

  static Future<void> rescheduleAll({
    required bool enabled,
    required List<EventItem> events,
    required List<TaskItem> tasks,
    required List<Countdown> countdowns,
  }) async {
    await init();
    if (!_ready) return;
    try {
      await _plugin.cancelAll();
      if (!enabled) return;
      final mode = await _mode();
      final now = DateTime.now();
      final today = dateOnly(now);
      var id = 1;
      const maxAlarms = 400;

      Future<void> sched(String title, String body, DateTime when) async {
        if (!when.isAfter(now) || id >= maxAlarms) return;
        await _at(id++, title, body, when, mode);
      }

      for (final e in events) {
        if (e.remindMinutes == null) continue;
        for (var i = 0; i <= 45; i++) {
          final d = today.add(Duration(days: i));
          if (!e.occursOn(d)) continue;
          final start = e.onDay(d);
          await sched(e.title, '${_remindText(e.remindMinutes!)} \u00b7 ${DateFormat('h:mm a').format(start)}',
              start.subtract(Duration(minutes: e.remindMinutes!)));
        }
      }

      for (final t in tasks) {
        if (t.done || t.due == null) continue;
        final d = t.due!;
        await sched('Task due today', t.title, DateTime(d.year, d.month, d.day, 9));
      }

      for (final c in countdowns) {
        final d = c.target;
        await sched('Tomorrow: ${c.title}', c.note.isEmpty ? 'Your countdown is almost here.' : c.note,
            DateTime(d.year, d.month, d.day, 9).subtract(const Duration(days: 1)));
        await sched('Today: ${c.title}', c.note.isEmpty ? 'The day is here.' : c.note, DateTime(d.year, d.month, d.day, 9));
      }
    } catch (e) {
      debugPrint('Scheduling failed: $e');
    }
  }
}