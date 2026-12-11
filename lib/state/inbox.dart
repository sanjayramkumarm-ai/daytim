import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class InboxItem {
  final String key, kind, title, body; // kind: event | task | countdown
  final DateTime when;
  bool read;
  InboxItem({required this.key, required this.kind, required this.title, required this.body, required this.when, this.read = false});

  Map<String, dynamic> toJson() => {'k': key, 'kind': kind, 't': title, 'b': body, 'w': when.millisecondsSinceEpoch, 'r': read};
  factory InboxItem.fromJson(Map<String, dynamic> m) => InboxItem(
        key: m['k'] as String,
        kind: (m['kind'] as String?) ?? 'event',
        title: (m['t'] as String?) ?? '',
        body: (m['b'] as String?) ?? '',
        when: DateTime.fromMillisecondsSinceEpoch(m['w'] as int),
        read: (m['r'] as bool?) ?? false,
      );
}

/// Reminders that have fired are kept here until the user deletes them.
class Inbox extends ChangeNotifier {
  Inbox._();
  static final Inbox i = Inbox._();
  static const _maxHistory = 300;

  List<InboxItem> history = [];
  List<InboxItem> _pending = [];
  bool _loaded = false;
  Timer? _timer;

  int get unread => history.where((h) => !h.read).length;

  List<InboxItem> _decode(String? s) {
    if (s == null || s.isEmpty) return [];
    try {
      return (jsonDecode(s) as List).map((e) => InboxItem.fromJson(Map<String, dynamic>.from(e as Map))).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _save() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString('inbox_history', jsonEncode(history.map((e) => e.toJson()).toList()));
      await p.setString('inbox_pending', jsonEncode(_pending.map((e) => e.toJson()).toList()));
    } catch (_) {}
  }

  Future<void> load() async {
    if (_loaded) return;
    try {
      final p = await SharedPreferences.getInstance();
      history = _decode(p.getString('inbox_history'));
      _pending = _decode(p.getString('inbox_pending'));
    } catch (_) {}
    _loaded = true;
    _timer ??= Timer.periodic(const Duration(seconds: 30), (_) => sync());
    await sync();
    notifyListeners();
  }

  /// Moves reminders whose time has passed from "scheduled" into the history.
  Future<void> sync() async {
    final now = DateTime.now();
    final due = _pending.where((x) => !x.when.isAfter(now)).toList();
    if (due.isEmpty) return;
    _pending.removeWhere((x) => !x.when.isAfter(now));
    final have = history.map((h) => h.key).toSet();
    for (final d in due) {
      if (!have.contains(d.key)) history.add(d);
    }
    history.sort((a, b) => b.when.compareTo(a.when));
    if (history.length > _maxHistory) history = history.sublist(0, _maxHistory);
    await _save();
    notifyListeners();
  }

  /// Called after every re-plan. Anything already due is saved to the history first,
  /// then the list of future reminders is replaced (so a completed task drops out).
  Future<void> setPending(List<InboxItem> items) async {
    await load();
    await sync();
    _pending = items;
    await _save();
  }

  Future<void> add(InboxItem item) async {
    await load();
    history.removeWhere((h) => h.key == item.key);
    history.add(item);
    history.sort((a, b) => b.when.compareTo(a.when));
    if (history.length > _maxHistory) history = history.sublist(0, _maxHistory);
    await _save();
    notifyListeners();
  }

  Future<void> markRead(String key) async {
    for (final h in history) {
      if (h.key == key && !h.read) h.read = true;
    }
    await _save();
    notifyListeners();
  }

  Future<void> markAllRead() async {
    for (final h in history) {
      h.read = true;
    }
    await _save();
    notifyListeners();
  }

  Future<void> delete(String key) async {
    history.removeWhere((h) => h.key == key);
    await _save();
    notifyListeners();
  }

  Future<void> deleteAll() async {
    history = [];
    await _save();
    notifyListeners();
  }

  /// Used on sign out.
  Future<void> clear() async {
    history = [];
    _pending = [];
    await _save();
    notifyListeners();
  }
}