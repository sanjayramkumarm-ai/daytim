import 'dart:io';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/models.dart';

class DataService {
  SupabaseClient get _db => Supabase.instance.client;
  String get uid => _db.auth.currentUser!.id;

  Future<List<EventItem>> events() async {
    final r = await _db.from('events').select().order('starts_at');
    return r.map<EventItem>((e) => EventItem.fromMap(e)).toList();
  }

  Future<List<TaskItem>> tasks() async {
    final r = await _db.from('tasks').select().order('created_at', ascending: false);
    return r.map<TaskItem>((e) => TaskItem.fromMap(e)).toList();
  }

  Future<List<Habit>> habits() async {
    final r = await _db.from('habits').select().order('created_at');
    return r.map<Habit>((e) => Habit.fromMap(e)).toList();
  }

  Future<List<Map<String, dynamic>>> habitLogs() async {
    final r = await _db.from('habit_logs').select('habit_id, day');
    return List<Map<String, dynamic>>.from(r);
  }

  Future<List<Countdown>> countdowns() async {
    final r = await _db.from('countdowns').select().order('date');
    return r.map<Countdown>((e) => Countdown.fromMap(e)).toList();
  }

  Future<Map<String, dynamic>?> profile() =>
      _db.from('profiles').select().eq('id', uid).maybeSingle();

  Future<void> saveProfile({String? name, String? avatarUrl}) async {
    final data = <String, dynamic>{'id': uid};
    if (name != null) data['name'] = name;
    if (avatarUrl != null) data['avatar_url'] = avatarUrl;
    await _db.from('profiles').upsert(data);
  }

  Future<void> addEvent({
    required String title,
    required DateTime startsAt,
    required int color,
    String notes = '',
    String? imageUrl,
    String repeatRule = 'none',
    int? remindMinutes,
    String alertType = 'both',
  }) =>
      _db.from('events').insert({
        'title': title,
        'starts_at': startsAt.toUtc().toIso8601String(),
        'color': color,
        'notes': notes,
        'image_url': imageUrl,
        'repeat_rule': repeatRule,
        'remind_minutes': remindMinutes,
        'alert_type': alertType,
      });

  Future<void> updateEvent(
    String id, {
    required String title,
    required DateTime startsAt,
    required int color,
    String notes = '',
    String? imageUrl,
    String repeatRule = 'none',
    int? remindMinutes,
    String alertType = 'both',
  }) =>
      _db.from('events').update({
        'title': title,
        'starts_at': startsAt.toUtc().toIso8601String(),
        'color': color,
        'notes': notes,
        'image_url': imageUrl,
        'repeat_rule': repeatRule,
        'remind_minutes': remindMinutes,
        'alert_type': alertType,
      }).eq('id', id);

  Future<void> updateTask(String id, {required String title, required String priority, DateTime? due, int? dueMinutes, String voiceMode = 'tts', String? voiceFile}) =>
      _db.from('tasks').update({'title': title, 'priority': priority, 'due': due == null ? null : dayKey(due), 'due_minutes': due == null ? null : dueMinutes, 'voice_mode': voiceMode, 'voice_file': voiceFile}).eq('id', id);

  Future<void> patchHabit(String id, Map<String, dynamic> data) => _db.from('habits').update(data).eq('id', id);

  Future<void> updateHabit(String id, String title, {String description = '', String repeatDays = '1,2,3,4,5,6,7', int? remindTime}) =>
      _db.from('habits').update({'title': title, 'description': description, 'repeat_days': repeatDays, 'remind_time': remindTime}).eq('id', id);

  Future<void> updateCountdown(String id, {required String title, required DateTime date, String note = '', bool repeatYearly = false}) =>
      _db.from('countdowns').update({'title': title, 'date': dayKey(date), 'note': note, 'repeat_yearly': repeatYearly}).eq('id', id);
  Future<void> addTask({required String title, required String priority, DateTime? due, int? dueMinutes, String voiceMode = 'tts', String? voiceFile}) =>
      _db.from('tasks').insert({'title': title, 'priority': priority, 'due': due == null ? null : dayKey(due), 'due_minutes': due == null ? null : dueMinutes, 'voice_mode': voiceMode, 'voice_file': voiceFile});

  Future<void> addHabit(String title, {String description = '', String repeatDays = '1,2,3,4,5,6,7', int? remindTime}) =>
      _db.from('habits').insert({'title': title, 'description': description, 'repeat_days': repeatDays, 'remind_time': remindTime});

  Future<void> addCountdown({required String title, required DateTime date, String note = '', bool repeatYearly = false}) =>
      _db.from('countdowns').insert({'title': title, 'date': dayKey(date), 'note': note, 'repeat_yearly': repeatYearly});

  Future<void> setTaskDone(String id, bool done) => _db.from('tasks').update({'done': done}).eq('id', id);

  Future<void> setHabitDone(String habitId, DateTime day, bool done) async {
    final k = dayKey(day);
    if (done) {
      await _db.from('habit_logs').upsert({'habit_id': habitId, 'day': k, 'user_id': uid}, onConflict: 'habit_id,day');
    } else {
      await _db.from('habit_logs').delete().eq('habit_id', habitId).eq('day', k);
    }
  }

  Future<void> delete(String table, String id) => _db.from(table).delete().eq('id', id);

  /// Uploads an image to the public `media` bucket under the user's folder and returns its URL.
  Future<String> uploadImage(File file, String prefix) async {
    final ext = file.path.split('.').last.toLowerCase();
    final path = '$uid/$prefix-${DateTime.now().millisecondsSinceEpoch}.$ext';
    await _db.storage.from('media').upload(path, file, fileOptions: const FileOptions(upsert: true));
    return _db.storage.from('media').getPublicUrl(path);
  }
}
