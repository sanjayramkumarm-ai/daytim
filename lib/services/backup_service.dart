import 'dart:convert';
import 'package:supabase_flutter/supabase_flutter.dart';

class BackupService {
  static SupabaseClient get _db => Supabase.instance.client;
  static const _tables = ['events', 'tasks', 'habits', 'habit_logs', 'countdowns'];

  static Future<String> export() async {
    final out = <String, dynamic>{'app': 'daytim', 'version': 1, 'exported_at': DateTime.now().toIso8601String()};
    for (final t in _tables) {
      out[t] = await _db.from(t).select();
    }
    return const JsonEncoder.withIndent('  ').convert(out);
  }

  static Map<String, dynamic> _clean(Map<String, dynamic> r) =>
      Map<String, dynamic>.from(r)..removeWhere((k, _) => k == 'id' || k == 'user_id' || k == 'created_at');

  static List<Map<String, dynamic>> _rows(Map<String, dynamic> m, String t) =>
      ((m[t] as List?) ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();

  /// Adds the backup's items to the current account. Returns how many items were added.
  static Future<int> importJson(String text) async {
    final m = jsonDecode(text);
    if (m is! Map<String, dynamic> || m['app'] != 'daytim') {
      throw 'This is not a DayTim backup';
    }
    var n = 0;
    for (final t in ['events', 'tasks', 'countdowns']) {
      final list = _rows(m, t).map(_clean).toList();
      if (list.isNotEmpty) {
        await _db.from(t).insert(list);
        n += list.length;
      }
    }
    final idMap = <String, String>{};
    for (final h in _rows(m, 'habits')) {
      final row = await _db.from('habits').insert(_clean(h)).select().single();
      idMap[h['id'] as String] = row['id'] as String;
      n++;
    }
    final logs = <Map<String, dynamic>>[];
    for (final l in _rows(m, 'habit_logs')) {
      final newId = idMap[l['habit_id']];
      if (newId != null) logs.add({'habit_id': newId, 'day': l['day']});
    }
    if (logs.isNotEmpty) await _db.from('habit_logs').insert(logs);
    return n;
  }

  static Future<void> deleteAll() async {
    const none = '00000000-0000-0000-0000-000000000000';
    for (final t in ['habit_logs', 'moods', 'habits', 'events', 'tasks', 'countdowns']) {
      await _db.from(t).delete().neq('id', none);
    }
  }
}