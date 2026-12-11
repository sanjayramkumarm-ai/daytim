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
import '../state/inbox.dart';
import '../state/prefs.dart';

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

  // Rings with the phone's own ringtone and opens the call screen on the lock screen.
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
          sound: const UriAndroidNotificationSound('content://settings/system/ringtone_default'),
          audioAttributesUsage: AudioAttributesUsage.alarm,
          additionalFlags: Int32List.fromList(<int>[4]),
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
            builder: (_) => CallScreen(
              id: m['id'] as int,
              title: m['t'] as String,
              body: m['b'] as String,
              mode: (m['v'] as String?) ?? 'tts',
              file: m['f'] as String?,
              speech: (m['s'] as String?) ?? 'Reminder: ${m['t']}.',
            ),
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

  static Future<void> _at(int id, String title, String body, DateTime when, AndroidScheduleMode mode,
      {bool call = false, String voice = 'tts', String? file, String? speech}) {
    return _plugin.zonedSchedule(
      id,
      title,
      body,
      tz.TZDateTime.from(when, tz.UTC),
      call ? _callDetails : _details,
      androidScheduleMode: mode,
      payload: call ? jsonEncode({'call': true, 'id': id, 't': title, 'b': body, 'v': voice, 'f': file, 's': speech}) : null,
    );
  }

  static Future<void> testIn(int seconds, {bool call = false}) async {
    await init();
    try {
      await _at(call ? 9997 : 9999, call ? 'Incoming reminder' : 'DayTim', 'Reminders are working', DateTime.now().add(Duration(seconds: seconds)), await _mode(),
          call: call, speech: 'This is a test of your DayTim voice alert.');
    } catch (e) {
      debugPrint('Test reminder failed: $e');
    }
  }

  static Future<void> snooze(String title, String body, {int? minutes, String voice = 'tts', String? file, String? speech}) async {
    try {
      await _at(9998, title, body, DateTime.now().add(Duration(minutes: minutes ?? Prefs.i.snoozeMinutes)), await _mode(),
          call: true, voice: voice, file: file, speech: speech);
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

  static String _lower(String s) => s.isEmpty ? s : s[0].toLowerCase() + s.substring(1);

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
      if (!enabled) {
        await Inbox.i.setPending([]);
        return;
      }
      final mode = await _mode();
      final now = DateTime.now();
      final today = dateOnly(now);
      var id = 1;
      const maxAlarms = 400;
      final planned = <InboxItem>[];

      Future<void> sched(String key, String kind, String title, String body, DateTime when,
          {String style = 'both', String voice = 'tts', String? file, String? speech}) async {
        if (!when.isAfter(now) || id >= maxAlarms) return;
        planned.add(InboxItem(key: '$key@${when.millisecondsSinceEpoch}', kind: kind, title: title, body: body, when: when));
        if (style != 'call') await _at(id++, title, body, when, mode);
        if (style == 'call' || style == 'both') {
          await _at(id++, title, body, when, mode, call: true, voice: voice, file: file, speech: speech);
        }
      }

      // Events: one-time events ring once on their own date; only repeating events ring on more days.
      for (final e in events) {
        if (e.remindMinutes == null) continue;
        final starts = <DateTime>[];
        if (e.repeats) {
          for (var i = 0; i <= 45; i++) {
            final d = today.add(Duration(days: i));
            if (e.occursOn(d)) starts.add(e.onDay(d));
          }
        } else {
          starts.add(e.startsAt);
        }
        for (final start in starts) {
          await sched('event:${e.id}', 'event', e.title, '${_remindText(e.remindMinutes!)} \u00b7 ${DateFormat('h:mm a').format(start)}',
              start.subtract(Duration(minutes: e.remindMinutes!)),
              style: e.alertType, speech: 'Reminder: ${e.title}.');
        }
      }

      // Tasks: only on the due date and time. Done tasks are skipped.
      // The call speaks the task name, or plays the user's own recording.
      for (final t in tasks) {
        if (t.done || t.due == null) continue;
        final d = t.due!;
        final m = t.dueMinutes ?? Prefs.i.defaultTaskMinutes;
        await sched('task:${t.id}', 'task', t.title, t.dueMinutes == null ? 'Task due today' : 'Task due now',
            DateTime(d.year, d.month, d.day, m ~/ 60, m % 60),
            style: 'both', voice: t.voiceMode, file: t.voiceFile, speech: "It's time to ${_lower(t.title)}.");
      }

      for (final c in countdowns) {
        final d = c.target;
        await sched('cd-pre:${c.id}', 'countdown', 'Tomorrow: ${c.title}', c.note.isEmpty ? 'Your countdown is almost here.' : c.note,
            DateTime(d.year, d.month, d.day, 9).subtract(const Duration(days: 1)),
            style: 'notify');
        await sched('cd:${c.id}', 'countdown', 'Today: ${c.title}', c.note.isEmpty ? 'The day is here.' : c.note,
            DateTime(d.year, d.month, d.day, 9),
            style: 'both', speech: 'Today is ${c.title}.');
      }

      await Inbox.i.setPending(planned);
    } catch (e) {
      debugPrint('Scheduling failed: $e');
    }
  }
}