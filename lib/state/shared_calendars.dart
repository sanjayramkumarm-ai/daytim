import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/models.dart';

class SharedCalendar {
  final String id, ownerId, name;
  final int color;
  SharedCalendar({required this.id, required this.ownerId, required this.name, required this.color});
  factory SharedCalendar.fromMap(Map<String, dynamic> m) =>
      SharedCalendar(id: m['id'], ownerId: m['owner_id'], name: m['name'], color: (m['color'] as num?)?.toInt() ?? 0xFFE8501F);
}

class CalMember {
  final String id, calendarId, email, role, status;
  final String? userId;
  CalMember({required this.id, required this.calendarId, required this.email, required this.role, required this.status, this.userId});
  factory CalMember.fromMap(Map<String, dynamic> m) => CalMember(
        id: m['id'],
        calendarId: m['calendar_id'],
        userId: m['user_id'],
        email: (m['email'] as String).toLowerCase(),
        role: m['role'] ?? 'view',
        status: m['status'] ?? 'pending',
      );
}

class SharedEvent {
  final String id, calendarId;
  final EventItem item;
  SharedEvent({required this.id, required this.calendarId, required this.item});
  factory SharedEvent.fromMap(Map<String, dynamic> m) => SharedEvent(id: m['id'], calendarId: m['calendar_id'], item: EventItem.fromMap(m));
}

class SharedCals extends ChangeNotifier {
  SharedCals._();
  static final SharedCals i = SharedCals._();

  SupabaseClient get _db => Supabase.instance.client;
  String get uid => _db.auth.currentUser?.id ?? '';
  String get myEmail => (_db.auth.currentUser?.email ?? '').toLowerCase();

  List<SharedCalendar> calendars = [];
  List<CalMember> members = [];
  List<SharedEvent> events = [];
  bool loading = false;
  String? error;
  String _forUser = '';

  // ---- lookups ----
  SharedCalendar? byId(String id) {
    for (final c in calendars) {
      if (c.id == id) return c;
    }
    return null;
  }

  List<CalMember> membersOf(String calId) => members.where((m) => m.calendarId == calId).toList();
  List<CalMember> get invites => members.where((m) => m.status == 'pending' && m.email == myEmail).toList();
  String calendarName(String id) => byId(id)?.name ?? 'a calendar';

  bool isJoined(SharedCalendar c) =>
      c.ownerId == uid || members.any((m) => m.calendarId == c.id && m.userId == uid && m.status == 'accepted');

  bool canEdit(SharedCalendar c) =>
      c.ownerId == uid || members.any((m) => m.calendarId == c.id && m.userId == uid && m.status == 'accepted' && m.role == 'edit');

  CalMember? myMembership(String calId) {
    for (final m in members) {
      if (m.calendarId == calId && m.userId == uid && m.status == 'accepted') return m;
    }
    return null;
  }

  List<MapEntry<DateTime, SharedEvent>> upcoming(String calId, {int days = 60}) {
    final today = dateOnly(DateTime.now());
    final out = <MapEntry<DateTime, SharedEvent>>[];
    for (var n = 0; n < days; n++) {
      final d = today.add(Duration(days: n));
      final list = events.where((e) => e.calendarId == calId && e.item.occursOn(d)).toList()
        ..sort((a, b) => (a.item.startsAt.hour * 60 + a.item.startsAt.minute).compareTo(b.item.startsAt.hour * 60 + b.item.startsAt.minute));
      for (final e in list) {
        out.add(MapEntry(d, e));
      }
    }
    return out;
  }

  // ---- loading ----
  Future<void> load() async {
    if (uid.isEmpty) return;
    if (_forUser != uid) {
      calendars = [];
      members = [];
      events = [];
      _forUser = uid;
    }
    loading = true;
    notifyListeners();
    try {
      final c = await _db.from('calendars').select().order('created_at');
      final m = await _db.from('calendar_members').select();
      final e = await _db.from('shared_events').select().order('starts_at');
      calendars = c.map<SharedCalendar>((r) => SharedCalendar.fromMap(r)).toList();
      members = m.map<CalMember>((r) => CalMember.fromMap(r)).toList();
      events = e.map<SharedEvent>((r) => SharedEvent.fromMap(r)).toList();
      error = null;
    } catch (e) {
      error = _msg(e);
    }
    loading = false;
    notifyListeners();
  }

  String _msg(Object e) {
    final s = e.toString();
    if (s.contains('duplicate key') || s.contains('23505')) return 'That person is already invited to this calendar';
    if (s.contains('schema cache') || s.contains('does not exist')) return 'The shared calendar tables are missing. Run the Supabase SQL for this feature first.';
    if (e is PostgrestException) return e.message;
    return s;
  }

  Future<String?> _run(Future<dynamic> Function() action) async {
    try {
      await action();
      await load();
      return null;
    } catch (e) {
      return _msg(e);
    }
  }

  // ---- calendars ----
  Future<String?> createCalendar(String name, int color) =>
      _run(() => _db.from('calendars').insert({'owner_id': uid, 'name': name, 'color': color}));
  Future<String?> deleteCalendar(String id) => _run(() => _db.from('calendars').delete().eq('id', id));

  // ---- members ----
  Future<String?> invite(String calId, String email, String role) {
    final e = email.trim().toLowerCase();
    if (!e.contains('@') || !e.contains('.')) return Future.value('Enter a valid email address');
    if (e == myEmail) return Future.value('That is your own email');
    return _run(() => _db.from('calendar_members').insert({'calendar_id': calId, 'email': e, 'role': role}));
  }

  Future<String?> accept(String inviteId) => _run(() => _db.rpc('accept_invite', params: {'invite_id': inviteId}));
  Future<String?> removeMember(String memberId) => _run(() => _db.from('calendar_members').delete().eq('id', memberId));
  Future<String?> setRole(String memberId, String role) => _run(() => _db.from('calendar_members').update({'role': role}).eq('id', memberId));

  // ---- events ----
  Future<String?> addEvent(String calId, String title, DateTime at, int color, String repeat) => _run(() => _db.from('shared_events').insert({
        'calendar_id': calId,
        'created_by': uid,
        'title': title,
        'starts_at': at.toUtc().toIso8601String(),
        'color': color,
        'repeat_rule': repeat,
      }));

  Future<String?> updateEvent(String id, String title, DateTime at, String repeat) => _run(() => _db.from('shared_events').update({
        'title': title,
        'starts_at': at.toUtc().toIso8601String(),
        'repeat_rule': repeat,
      }).eq('id', id));

  Future<String?> deleteEvent(String id) => _run(() => _db.from('shared_events').delete().eq('id', id));
}