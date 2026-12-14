import '../widgets/motion4.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/models.dart';
import '../services/notification_service.dart';
import 'app_state.dart';

class BadgeInfo {
  final String emoji, title, desc;
  final bool earned;
  const BadgeInfo(this.emoji, this.title, this.desc, this.earned);
}

class Stats {
  final int xp, level, streak, best, checkins, tasksDone, moodLogs;
  final String title;
  final List<BadgeInfo> badges;
  Stats({required this.xp, required this.level, required this.streak, required this.best, required this.checkins, required this.tasksDone, required this.moodLogs, required this.title, required this.badges});
  int get levelStart => 40 * (level - 1) * (level - 1);
  int get levelEnd => 40 * level * level;
  double get progress => ((xp - levelStart) / (levelEnd - levelStart)).clamp(0.0, 1.0);
  int get toNext => levelEnd - xp;
}

class Progress extends ChangeNotifier {
  Progress._();
  static final Progress i = Progress._();

  static const moodEmoji = ['😢', '😔', '😐', '🙂', '😄'];
  static const moodLabel = ['Awful', 'Low', 'Okay', 'Good', 'Great'];
  static const _titles = ['Beginner', 'Explorer', 'Achiever', 'Pro', 'Master', 'Legend'];

  Map<String, int> moods = {};

  Future<void> loadMoods() async {
    try {
      final rows = await Supabase.instance.client.from('moods').select();
      moods = {for (final r in rows) (r['day'] as String).substring(0, 10): (r['mood'] as num).toInt()};
      notifyListeners();
    } catch (_) {}
  }

  /// Saves today's mood. Returns null on success, or an error message.
  Future<String?> setMood(int v) async {
    final uid = Supabase.instance.client.auth.currentUser?.id;
    if (uid == null) return 'Not signed in';
    final key = dayKey(DateTime.now());
    try {
      await Supabase.instance.client.from('moods').upsert({'user_id': uid, 'day': key, 'mood': v}, onConflict: 'user_id,day');
      moods[key] = v;
      notifyListeners();
      return null;
    } catch (e) {
      return e.toString();
    }
  }

  static Stats stats(AppState s) {
    final by = s.logCountByDay;
    final checkins = s.totalHabitLogs;
    final tasksDone = s.tasks.where((t) => t.done).length;
    final moodLogs = i.moods.length;
    final xp = checkins * 10 + tasksDone * 20 + moodLogs * 5;
    final level = 1 + math.sqrt(xp / 40).floor();

    var d = dateOnly(DateTime.now());
    if ((by[dayKey(d)] ?? 0) == 0) d = d.subtract(const Duration(days: 1));
    var streak = 0;
    while ((by[dayKey(d)] ?? 0) > 0) {
      streak++;
      d = d.subtract(const Duration(days: 1));
    }

    final days = by.keys.map((k) {
      final x = DateTime.parse(k);
      return DateTime.utc(x.year, x.month, x.day);
    }).toList()
      ..sort();
    var best = 0, run = 0;
    DateTime? prev;
    for (final x in days) {
      run = (prev != null && x.difference(prev).inDays == 1) ? run + 1 : 1;
      if (run > best) best = run;
      prev = x;
    }

    final perfect = s.habits.isNotEmpty && by.values.any((n) => n >= s.habits.length);
    final badges = [
      BadgeInfo('🌱', 'First step', 'Complete your first habit check-in', checkins >= 1),
      BadgeInfo('🔥', '3-day streak', 'Check in 3 days in a row', best >= 3),
      BadgeInfo('⚡', '7-day streak', 'Check in 7 days in a row', best >= 7),
      BadgeInfo('🏆', '30-day streak', 'Check in 30 days in a row', best >= 30),
      BadgeInfo('✅', 'Task master', 'Finish 10 tasks', tasksDone >= 10),
      BadgeInfo('💯', 'Perfect day', 'Complete all your habits in one day', perfect),
      BadgeInfo('📅', 'Planner', 'Create 10 events', s.events.length >= 10),
      BadgeInfo('😀', 'Mood keeper', 'Log your mood 7 times', moodLogs >= 7),
      BadgeInfo('⭐', 'Level 5', 'Reach level 5', level >= 5),
    ];
    return Stats(
      xp: xp, level: level, streak: streak, best: best, checkins: checkins, tasksDone: tasksDone, moodLogs: moodLogs,
      title: _titles[(level - 1).clamp(0, _titles.length - 1)], badges: badges,
    );
  }

  /// Loads moods and shows a "Level up!" popup when the level went up.
  static Future<void> refresh(AppState s) async {
    await i.loadMoods();
    await checkLevel(s);
  }

  static Future<void> checkLevel(AppState s) async {
    try {
      if (s.error != null) return;
      final st = stats(s);
      final p = await SharedPreferences.getInstance();
      final earnedNow = <String>[for (final b in st.badges) if (b.earned) b.title];
      final seen = p.getStringList('seenBadges');
      if (seen == null) {
        await p.setStringList('seenBadges', earnedNow);
      } else {
        final fresh = st.badges.where((b) => b.earned && !seen.contains(b.title)).toList();
        if (fresh.isNotEmpty) {
          await p.setStringList('seenBadges', earnedNow);
          final ov = navKey.currentState?.overlay;
          if (ov != null) {
            for (var k = 0; k < fresh.length && k < 3; k++) {
              final b = fresh[k];
              Future.delayed(Duration(milliseconds: 3200 * k), () {
                try {
                  if (ov.mounted) showAchievement(ov.context, emoji: b.emoji, title: b.title, subtitle: 'Badge unlocked', on: ov);
                } catch (_) {}
              });
            }
          }
        }
      }
      final last = p.getInt('lastLevel');
      if (last == null) {
        await p.setInt('lastLevel', st.level);
        return;
      }
      if (st.level <= last) return;
      final ctx = navKey.currentState?.overlay?.context;
      if (ctx == null) return;
      await p.setInt('lastLevel', st.level);
      if (!ctx.mounted) return;
      showDialog(
        context: ctx,
        builder: (d) => AlertDialog(
          title: const Text('🎉 Level up!'),
          content: Text('You reached Level ${st.level}: ${st.title}.\nKeep your streak going!'),
          actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('Nice!'))],
        ),
      );
    } catch (_) {}
  }
}