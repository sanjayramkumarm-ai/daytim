import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

const supportEmail = 'sanjayram.business@gmail.com';
const appVersion = '1.2.0';

class Prefs extends ChangeNotifier {
  Prefs._();
  static final Prefs i = Prefs._();
  SharedPreferences? _p;
  bool loaded = false;

  String themeMode = 'dark';
  String defaultAlert = 'both';
  int _remind = 10;
  int snoozeMinutes = 5;
  int defaultTaskMinutes = 540;
  bool use24h = false;
  String dateFormat = 'dd/MM/yyyy';
  bool appLock = false;

  int? get defaultRemind => _remind < 0 ? null : _remind;
  DateFormat get timeFmt => use24h ? DateFormat('HH:mm') : DateFormat('h:mm a');
  DateFormat get dateFmt => DateFormat(dateFormat);

  Future<void> load() async {
    if (loaded) return;
    try {
      final p = _p = await SharedPreferences.getInstance();
      themeMode = p.getString('themeMode') ?? ((p.getBool('dark') ?? true) ? 'dark' : 'light');
      defaultAlert = p.getString('defaultAlert') ?? 'both';
      _remind = p.getInt('defaultRemind') ?? 10;
      snoozeMinutes = p.getInt('snoozeMinutes') ?? 5;
      defaultTaskMinutes = p.getInt('defaultTaskMinutes') ?? 540;
      use24h = p.getBool('use24h') ?? false;
      dateFormat = p.getString('dateFormat') ?? 'dd/MM/yyyy';
      appLock = p.getBool('appLock') ?? false;
    } catch (_) {}
    loaded = true;
    notifyListeners();
  }

  Future<void> _save(String k, Object v) async {
    notifyListeners();
    try {
      final p = _p ?? await SharedPreferences.getInstance();
      if (v is bool) {
        await p.setBool(k, v);
      } else if (v is int) {
        await p.setInt(k, v);
      } else if (v is String) {
        await p.setString(k, v);
      }
    } catch (_) {}
  }

  void setThemeMode(String v) { themeMode = v; _save('themeMode', v); }
  void setDefaultAlert(String v) { defaultAlert = v; _save('defaultAlert', v); }
  void setDefaultRemind(int? v) { _remind = v ?? -1; _save('defaultRemind', _remind); }
  void setSnooze(int v) { snoozeMinutes = v; _save('snoozeMinutes', v); }
  void setDefaultTaskMinutes(int v) { defaultTaskMinutes = v; _save('defaultTaskMinutes', v); }
  void setUse24h(bool v) { use24h = v; _save('use24h', v); }
  void setDateFormat(String v) { dateFormat = v; _save('dateFormat', v); }
  void setAppLock(bool v) { appLock = v; _save('appLock', v); }
}
