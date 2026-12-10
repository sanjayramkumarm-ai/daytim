import 'package:daytim/state/prefs.dart';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:intl/intl.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import '../models/models.dart';
import '../screens/call_screen.dart';

final GlobalKey<NavigatorState> navKey = GlobalKey<NavigatorState>();

class NotificationService {
  static final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;
  static bool _showing = false;

  static const NotificationDetails _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'daytim_reminders',
      'Reminders',
      channelDescription: 'Event, task and countdown reminders',
      importance: Importance.high,
      priority: Priority.high,
    ),
  );

  // Rings like an incoming call / alarm and opens a full screen on the lock screen.
  static NotificationDetails get _callDetails => NotificationDetails(
        android: AndroidNotificationDetails(
          'daytim_calls2',
          'Call alerts',
          channelDescription: 'Rings like a call for important events',
          importance: Importance.max,
          priority: Priority.max,
          category: AndroidNotificationCategory.alarm,
          fullScreenIntent: true,
          ongoing: true,
          autoCancel: false,
          playSound: true,
          sound: UriAndroidNotificationSound('content://settings/system/ringtone_default'),
          audioAttributesUsage: AudioAttributesUsage.alarm,
          additionalFlags: Int32List.fromList(<int>[4]), // keep ringing until dismissed
          visibility: NotificationVisibility.public,
          timeoutAfter: 60000,
        ),
      );

  static AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  static Future<void> init() async {
    if (_ready) return;
    try {
      tzdata.initializeTimeZones();
      const android = AndroidInitializationSettings('@mipmap/ic_launcher');
      await _plugin.initialize(
        const InitializationSettings(android: android),
        onDidReceiveNotificationResponse: (r) => _open(r.payload),
      );
      _ready = true;
      final launch = await _plugin.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp ?? false) {
        final p = launch!.notificationResponse?.payload;
        Future.delayed(const Duration(milliseconds: 1500), () => _open(p));
      }
    } catch (e) {
      debugPrint('Notification init failed: $e');
    }
  }

  static void _open(String? payload) {
    if (payload == null) return;
    try {
      final m = jsonDecode(payload) as Map<String, dynamic>;
      if (m['call'] != true) return;
      final nav = navKey.currentState;
      if (nav == null || _showing) return;
      _showing = true;
      nav
          .push(MaterialPageRoute(
            fullscreenDialog: true,
            builder: (_) => CallScreen(id: m['id'] as int, title: m['t'] as String, body: m['b'] as String),
          ))
          .whenComplete(() => _showing = false);
    } catch (e) {
      debugPrint('Open call screen failed: $e');
    }
  }

  static Future<bool> requestPermission() async {
    await init();
    final a = _android;
    if (a == null) return false;
    var ok = false;
    try {
      ok = await a.requestNotificationsPermission() ?? false;
      final canExact = await a.canScheduleExactNotifications() ?? false;
      if (!canExact) await a.requestExactAlarmsPermission();
    } catch (e) {
      debugPrint('Permission request failed: $e');
    }
    try {
      await a.requestFullScreenIntentPermission();
    } catch (e) {
      debugPrint('Full-screen permission request failed: $e');
    }
    return ok;
  }

  static Future<void> openFullScreenSettings() async {
    await init();
    try {
      await _android?.requestFullScreenIntentPermission();
    } catch (e) {
      debugPrint('Full-screen settings failed: $e');
    }
  }

  static Future<Map<String, bool>> status() async {
    await init();
    final a = _android;
    return {
      'Notifications allowed': await a?.areNotificationsEnabled() ?? false,
      'Exact alarms allowed': await a?.canScheduleExactNotifications() ?? false,
    };
  }

  static Future<void> cancelAll() async {
    await init();
    try {
      await _plugin.cancelAll();
    } catch (e) {
      debugPrint('cancelAll failed: $e');
    }
  }

  static Future<void> dismiss(int id) async {
    try {
      await _plugin.cancel(id);
    } catch (_) {}
  }

  static Future<AndroidScheduleMode> _mode() async {
    final exact = await _android?.canScheduleExactNotifications() ?? false;
    return exact ? AndroidScheduleMode.exactAllowWhileIdle : AndroidScheduleMode.inexactAllowWhileIdle;
  }

  static Future<void> _at(int id, String title, String body, DateTime when, AndroidScheduleMode mode, {bool call = false}) {
    return _plugin.zonedSchedule(
      id,
      title,
      body,
      tz.TZDateTime.from(when, tz.UTC),
      call ? _callDetails : _details,
      androidScheduleMode: mode,
      payload: call ? jsonEncode({'call': true, 'id': id, 't': title, 'b': body}) : null,
    );
  }

  static Future<void> testIn(int seconds, {bool call = false}) async {
    await init();
    try {
      await _at(call ? 9997 : 9999, call ? 'Incoming reminder' : 'DayTim', 'Reminders are working', DateTime.now().add(Duration(seconds: seconds)), await _mode(), call: call);
    } catch (e) {
      debugPrint('Test reminder failed: $e');
    }
  }

  static Future<void> snooze(String title, String body, {int? minutes}) async {
    try {
      await _at(9998, title, body, DateTime.now().add(Duration(minutes: minutes ?? Prefs.i.snoozeMinutes)), await _mode(), call: true);
    } catch (e) {
      debugPrint('Snooze failed: $e');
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

      Future<void> sched(String title, String body, DateTime when, {String style = 'both'}) async {
        if (!when.isAfter(now) || id >= maxAlarms) return;
        if (style != 'call') await _at(id++, title, body, when, mode);
        if (style == 'call' || style == 'both') await _at(id++, title, body, when, mode, call: true);
      }

      for (final e in events) {
        if (e.remindMinutes == null) continue;
        for (var i = 0; i <= 45; i++) {
          final d = today.add(Duration(days: i));
          if (!e.occursOn(d)) continue;
          final start = e.onDay(d);
          await sched(e.title, '${_remindText(e.remindMinutes!)} \u00b7 ${Prefs.i.timeFmt.format(start)}',
              start.subtract(Duration(minutes: e.remindMinutes!)),
              style: e.alertType);
        }
      }

      for (final t in tasks) {
        if (t.done || t.due == null) continue;
        final d = t.due!;
        final m = t.dueMinutes ?? Prefs.i.defaultTaskMinutes;
        await sched(t.dueMinutes == null ? 'Task due today' : 'Task due now', t.title, DateTime(d.year, d.month, d.day, m ~/ 60, m % 60));
      }

      for (final c in countdowns) {
        final d = c.target;
        await sched('Tomorrow: ${c.title}', c.note.isEmpty ? 'Your countdown is almost here.' : c.note,
            DateTime(d.year, d.month, d.day, 9).subtract(const Duration(days: 1)));
        await sched('Today: ${c.title}', c.note.isEmpty ? 'The day is here.' : c.note, DateTime(d.year, d.month, d.day, 9), style: 'both');
      }
    } catch (e) {
      debugPrint('Scheduling failed: $e');
    }
  }
}