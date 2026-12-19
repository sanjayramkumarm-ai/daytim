import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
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
  static int _tries = 0;
  static Object? _lastId;
  static DateTime _lastAt = DateTime(2000);
  /// True when the call came in by ringing, so the app closes again after the call.
  static bool closeAfterCall = false;

  static final List<({int id, DateTime when, String payload})> _due = [];
  static Timer? _timer;

  static void _track(int id, DateTime when, String payload) {
    _due.removeWhere((x) => x.id == id);
    _due.add((id: id, when: when, payload: payload));
    _timer ??= Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  static void _tick() {
    if (_due.isEmpty || _showing) return;
    if (WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) return;
    final now = DateTime.now();
    for (final x in List.of(_due)) {
      if (now.isBefore(x.when)) continue;
      _due.remove(x);
      if (now.difference(x.when).inSeconds > 20) continue;
      _open(x.payload, fromApp: true);
      break;
    }
  }

  /// Total calls for one task (the first call plus retries) and the gap between them.
  static const int callAttempts = 6;
  static const int retryMinutes = 2;

  /// The app sets this so the Tasks list refreshes after a task is completed by a call.
  static void Function()? onTaskCompleted;

  static const NotificationDetails _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'daytim_reminders',
      'Reminders',
      channelDescription: 'Event, task and countdown reminders',
      importance: Importance.high,
      priority: Priority.high,
    ),
  );

  // Rings like an incoming phone call: the phone's call ringtone, call category, full-screen screen.
  static NotificationDetails get _callDetails => NotificationDetails(
        android: AndroidNotificationDetails(
          'daytim_calls3',
          'DAYTIM calls',
          channelDescription: 'Incoming-call style reminders',
          importance: Importance.max,
          priority: Priority.max,
          category: AndroidNotificationCategory.call,
          fullScreenIntent: true,
          ongoing: true,
          autoCancel: false,
          playSound: true,
          sound: const UriAndroidNotificationSound('content://settings/system/ringtone_default'),
          audioAttributesUsage: AudioAttributesUsage.notificationRingtone,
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
        Future.delayed(const Duration(milliseconds: 1200), () => _open(p));
      }
    } catch (e) {
      debugPrint('Notification init failed: $e');
    }
  }

  static void _open(String? payload, {bool fromApp = false}) {
    if (payload == null) return;
    try {
      final m = jsonDecode(payload) as Map<String, dynamic>;
      if (m['call'] != true) return;
      if (_showing) return;
      final nav = navKey.currentState;
      if (nav == null) {
        if (_tries < 25) {
          _tries++;
          Future.delayed(const Duration(milliseconds: 400), () => _open(payload, fromApp: fromApp));
        }
        return;
      }
      _tries = 0;
      final callKey = m['id'];
      if (_lastId == callKey && DateTime.now().difference(_lastAt).inSeconds < 30) return;
      _lastId = callKey;
      _lastAt = DateTime.now();
      _showing = true;
      closeAfterCall = !fromApp;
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
              taskId: m['tid'] as String?,
              due: (m['due'] as num?)?.toInt(),
              habitId: m['hid'] as String?,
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

  // ---- call attempts for one task get fixed ids, so they can be cancelled one by one ----
  static int _hash(String s) {
    var h = 17;
    for (final c in s.codeUnits) {
      h = (h * 31 + c) & 0x7fffffff;
    }
    return h;
  }

  static int _callId(String taskId, int k) => 100000 + (_hash(taskId) % 100000) * 10 + k;

  static Future<void> cancelTaskCalls(String taskId) async {
    for (var k = 0; k < 10; k++) {
      await dismiss(_callId(taskId, k));
    }
  }

  /// Respond finished: mark the task done, stop the retries, add a history entry.
  static Future<void> completeTask(String taskId, String title) async {
    await cancelTaskCalls(taskId);
    try {
      await Supabase.instance.client.from('tasks').update({'done': true}).eq('id', taskId);
    } catch (e) {
      // offline: remember it and save it the next time the app loads
      try {
        final p = await SharedPreferences.getInstance();
        final l = p.getStringList('pending_done') ?? [];
        if (!l.contains(taskId)) {
          l.add(taskId);
          await p.setStringList('pending_done', l);
        }
      } catch (_) {}
    }
    final now = DateTime.now();
    await Inbox.i.add(InboxItem(
      key: 'done:$taskId@${now.millisecondsSinceEpoch}',
      kind: 'task',
      title: 'Completed: $title',
      body: 'Marked done after your DAYTIM call',
      when: now,
    ));
    onTaskCompleted?.call();
  }

  /// A habit call was answered and the voice finished: tick today's habit and add a history entry.
  static Future<void> completeHabit(String habitId, String title) async {
    final now = DateTime.now();
    final day = dayKey(now);
    try {
      final db = Supabase.instance.client;
      final have = await db.from('habit_logs').select('habit_id').eq('habit_id', habitId).eq('day', day);
      if (have.isEmpty) await db.from('habit_logs').insert({'habit_id': habitId, 'day': day});
    } catch (e) {
      debugPrint('Habit check-in failed: $e');
    }
    await Inbox.i.add(InboxItem(
      key: 'habit-done:$habitId@${now.millisecondsSinceEpoch}',
      kind: 'habit',
      title: 'Completed: $title',
      body: 'Habit ticked after your DAYTIM call',
      when: now,
    ));
    onTaskCompleted?.call();
  }

  static Future<void> flushPendingDone() async {
    try {
      final p = await SharedPreferences.getInstance();
      final l = p.getStringList('pending_done') ?? [];
      if (l.isEmpty) return;
      final left = <String>[];
      for (final id in l) {
        try {
          await Supabase.instance.client.from('tasks').update({'done': true}).eq('id', id);
        } catch (_) {
          left.add(id);
        }
      }
      await p.setStringList('pending_done', left);
    } catch (_) {}
  }

  /// "Stop reminders": no more calls for this task (until its date or time is changed).
  static Future<void> stopCalls(String taskId, int? due) async {
    await cancelTaskCalls(taskId);
    if (due == null) return;
    try {
      final p = await SharedPreferences.getInstance();
      final l = p.getStringList('stopped_calls') ?? [];
      final k = '$taskId@$due';
      if (!l.contains(k)) {
        l.add(k);
        await p.setStringList('stopped_calls', l);
      }
    } catch (_) {}
  }

  static Future<void> _at(int id, String title, String body, DateTime when, AndroidScheduleMode mode,
      {bool call = false, String voice = 'tts', String? file, String? speech, String? taskId, int? due, int attempt = 0, String? habitId}) {
    if (call) {
      _track(id, when, jsonEncode({'call': true, 'id': id, 't': title, 'b': body, 'v': voice, 'f': file, 's': speech, 'tid': taskId, 'due': due, 'a': attempt, 'hid': habitId}));
    }
    return _plugin.zonedSchedule(
      id,
      call ? 'DAYTIM is calling' : title,
      call ? title : body,
      tz.TZDateTime.from(when, tz.UTC),
      call ? _callDetails : _details,
      androidScheduleMode: mode,
      payload: call
          ? jsonEncode({'call': true, 'id': id, 't': title, 'b': body, 'v': voice, 'f': file, 's': speech, 'tid': taskId, 'due': due, 'a': attempt, 'hid': habitId})
          : null,
    );
  }

  static Future<void> testIn(int seconds, {bool call = false}) async {
    await init();
    try {
      await _at(call ? 9997 : 9999, call ? 'Test call' : 'DayTim', 'Reminders are working', DateTime.now().add(Duration(seconds: seconds)), await _mode(),
          call: call, speech: 'This is a test of your DayTim voice alert.');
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

  static String _lower(String s) => s.isEmpty ? s : s[0].toLowerCase() + s.substring(1);

  static Future<void> rescheduleAll({
    required bool enabled,
    required List<EventItem> events,
    required List<TaskItem> tasks,
    required List<Countdown> countdowns,
    List<Habit> habits = const [],
    bool Function(String habitId, DateTime day)? habitDone,
  }) async {
    await init();
    if (!_ready) return;
    try {
      _due.clear();
      // Only the scheduled ones are removed, so a call that is ringing right now keeps ringing.
      final pending = await _plugin.pendingNotificationRequests();
      for (final r in pending) {
        await _plugin.cancel(r.id);
      }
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

      Set<String> stopped = {};
      try {
        stopped = ((await SharedPreferences.getInstance()).getStringList('stopped_calls') ?? []).toSet();
      } catch (_) {}

      Future<void> sched(String key, String kind, String title, String body, DateTime when,
          {String style = 'both', String voice = 'tts', String? file, String? speech, String? habitId}) async {
        if (!when.isAfter(now) || id >= maxAlarms) return;
        planned.add(InboxItem(key: '$key@${when.millisecondsSinceEpoch}', kind: kind, title: title, body: body, when: when));
        if (style != 'call') await _at(id++, title, body, when, mode);
        if (style == 'call' || style == 'both') {
          await _at(id++, title, body, when, mode, call: true, voice: voice, file: file, speech: speech, habitId: habitId);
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

      // Tasks: a message at the due time, then DAYTIM calls. Unanswered calls repeat every
      // retryMinutes until the user responds (task completed) or presses Stop reminders.
      for (final t in tasks) {
        if (t.done || t.due == null) continue;
        final d = t.due!;
        final m = t.dueMinutes ?? Prefs.i.defaultTaskMinutes;
        final at = DateTime(d.year, d.month, d.day, m ~/ 60, m % 60);
        final dueMs = at.millisecondsSinceEpoch;

        await sched('task:${t.id}', 'task', t.title, t.dueMinutes == null ? 'Task due today' : 'Task due now', at, style: 'notify');

        if (stopped.contains('${t.id}@$dueMs')) continue;
        final speech = "It's time to ${_lower(t.title)} now!";
        for (var k = 0; k < callAttempts; k++) {
          final when = at.add(Duration(minutes: retryMinutes * k));
          if (!when.isAfter(now)) continue;
          if (k > 0) {
            planned.add(InboxItem(
              key: 'task-call:${t.id}:$k@${when.millisecondsSinceEpoch}',
              kind: 'task',
              title: 'Missed call: ${t.title}',
              body: 'DAYTIM called again',
              when: when,
            ));
          }
          await _at(_callId(t.id, k), t.title, 'Task due now', when, mode,
              call: true, voice: t.voiceMode, file: t.voiceFile, speech: speech, taskId: t.id, due: dueMs, attempt: k);
        }
      }

      // Habits: a message at the reminder time on each scheduled day (next 14 days).
      // A habit already ticked today does not remind again today.
      for (final h in habits) {
        final rt = h.remindTime;
        if (rt == null || h.paused) continue;
        for (var i = 0; i <= 14; i++) {
          final d = today.add(Duration(days: i));
          if (!h.scheduledOn(d)) continue;
          if (i == 0 && (habitDone?.call(h.id, d) ?? false)) continue;
          await sched('habit:${h.id}', 'habit', h.title, h.description.isEmpty ? 'Time for your habit' : h.description,
              DateTime(d.year, d.month, d.day, rt ~/ 60, rt % 60),
              style: h.voiceMode == 'none' ? 'notify' : 'both',
              voice: h.voiceMode,
              file: h.voiceFile,
              speech: "It's time to ${_lower(h.title)} now!",
              habitId: h.id);
        }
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