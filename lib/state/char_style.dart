import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../theme.dart';

enum CharSave { synced, local, failed }

class CharPalette {
  final String name;
  final Color? accent;
  final Color light, cream, shade;
  const CharPalette(this.name, this.accent, this.light, this.cream, this.shade);
}

/// Everything the user can customise about the assistant character.
/// Saved on the device first, then to the account (table: character_settings).
class CharStyle extends ChangeNotifier {
  CharStyle._();
  static final CharStyle i = CharStyle._();

  static const palettes = <CharPalette>[
    CharPalette('DAYTIM', null, Color(0xFFFFFCF8), Color(0xFFEDE4DA), Color(0xFFCDBFB0)),
    CharPalette('Midnight', Color(0xFFFFA45C), Color(0xFF8A8F98), Color(0xFF666B74), Color(0xFF41454C)),
    CharPalette('Mint', Color(0xFF14A38B), Color(0xFFF6FFFC), Color(0xFFDDF0EA), Color(0xFFB4D6CC)),
    CharPalette('Sky', Color(0xFF2F80ED), Color(0xFFFAFDFF), Color(0xFFDFEAF5), Color(0xFFB7C9DD)),
    CharPalette('Rose', Color(0xFFE5518D), Color(0xFFFFFAFC), Color(0xFFF5E1E8), Color(0xFFDDB9C6)),
    CharPalette('Gold', Color(0xFFC99A2E), Color(0xFFFFFDF5), Color(0xFFF1E8D0), Color(0xFFD4C49A)),
  ];
  static const eyeColorNames = ['Orange', 'Blue', 'Green', 'Violet', 'Pink'];
  static const eyeColors = <Color?>[null, Color(0xFF3B82F6), Color(0xFF22C55E), Color(0xFF8B5CF6), Color(0xFFEC4899)];
  static const eyeStyleNames = ['Classic', 'Big', 'Slim', 'Sparkle'];
  static const headNames = ['Rounded', 'Boxy', 'Pill'];
  static const outfitNames = ['DAYTIM', 'Professional', 'Casual', 'Student', 'Tech', 'Celebration', 'Winter', 'Summer'];
  static const hatNames = ['None', 'Cap', 'Beanie', 'Party', 'Graduate', 'Santa'];
  static const glassesNames = ['None', 'Round', 'Square', 'Shades'];
  static const envNames = ['None', 'Studio', 'Orange room', 'Workspace', 'Night', 'Achievement'];
  static const personalityNames = ['Friendly', 'Professional', 'Motivational', 'Playful', 'Minimal'];
  static const personalityNotes = [
    'Warm and welcoming.',
    'Calm and focused. Keeps celebrations small.',
    'Energetic and encouraging.',
    'Funny and expressive.',
    'Quiet. Only reacts to important things.',
  ];
  static const intensityNames = ['Subtle', 'Balanced', 'Expressive'];
  static const idleNames = ['Rare', 'Normal', 'Often'];

  static const _key = 'char_style_v1';
  static const _dirtyKey = 'char_style_dirty';

  int palette = 0, eyeColor = 0, eyeStyle = 0, head = 0, outfit = 0, hat = 0, glasses = 0, env = 0;
  int personality = 0, intensity = 1, idleFreq = 1;
  double speed = 1.0;
  bool eyeTracking = true, welcome = true, celebrate = true, voiceOn = true;

  bool ready = false;
  bool editing = false;
  bool _loading = false;
  int ts = 0;
  int _n = 0;

  CharPalette get pal => palettes[palette];
  Color get accent => pal.accent ?? DT.accent;
  Color get light => pal.light;
  Color get cream => pal.cream;
  Color get shade => pal.shade;
  Color get iris => eyeColors[eyeColor] ?? accent;
  Color get irisLight => (eyeColor == 0 && palette == 0) ? DT.amber : Color.lerp(iris, Colors.white, 0.4)!;
  double get eyeW => const [1.0, 1.12, 1.05, 1.0][eyeStyle];
  double get eyeH => const [1.0, 1.12, 0.72, 1.0][eyeStyle];
  double get headRadius => const [22.0, 11.0, 26.0][head];

  /// How big expressions and gestures are: intensity x personality.
  double get expr => const [0.55, 1.0, 1.35][intensity] * const [1.0, 0.8, 1.25, 1.4, 0.6][personality];

  /// Multiplier on the gap between idle actions (glances, head tilts). Bigger = calmer.
  double get idleGap => const [1.9, 1.0, 0.55][idleFreq] * const [1.0, 1.1, 0.9, 0.75, 1.6][personality];

  /// Gives an answer the voice of the chosen personality.
  String phrase(String r) {
    _n++;
    switch (personality) {
      case 0:
        return const ['Sure! ', 'Happy to help! ', 'Of course! '][_n % 3] + r;
      case 2:
        return r + const [' You can do this!', " Let's make today count!", ' One step at a time. You are doing great!'][_n % 3];
      case 3:
        return const ['Ooh, okay! ', 'Good question! ', 'Ta-da! '][_n % 3] + r + const [' Easy peasy.', ' Piece of cake!', ''][_n % 3];
      default:
        return r;
    }
  }

  void update(void Function() change) {
    change();
    notifyListeners();
  }

  void resetAppearance() {
    palette = 0;
    eyeColor = 0;
    eyeStyle = 0;
    head = 0;
    outfit = 0;
    hat = 0;
    glasses = 0;
    env = 0;
  }

  Map<String, dynamic> _body() => {
        'palette': palette,
        'eyeColor': eyeColor,
        'eyeStyle': eyeStyle,
        'head': head,
        'outfit': outfit,
        'hat': hat,
        'glasses': glasses,
        'env': env,
        'personality': personality,
        'intensity': intensity,
        'idleFreq': idleFreq,
        'speed': (speed * 100).round() / 100,
        'eyeTracking': eyeTracking,
        'welcome': welcome,
        'celebrate': celebrate,
        'voiceOn': voiceOn,
      };

  Map<String, dynamic> toJson() => {..._body(), 'ts': ts};
  String get signature => jsonEncode(_body());
  Map<String, dynamic> snapshot() => _body();

  void restore(Map<String, dynamic> m) {
    _apply(m);
    notifyListeners();
  }

  void _apply(Map<String, dynamic> m) {
    int g(String k, int d, int n) {
      final v = m[k];
      return (v is num && v >= 0 && v < n) ? v.toInt() : d;
    }

    bool b(String k, bool d) {
      final v = m[k];
      return v is bool ? v : d;
    }

    palette = g('palette', 0, palettes.length);
    eyeColor = g('eyeColor', 0, eyeColors.length);
    eyeStyle = g('eyeStyle', 0, eyeStyleNames.length);
    head = g('head', 0, headNames.length);
    outfit = g('outfit', 0, outfitNames.length);
    hat = g('hat', 0, hatNames.length);
    glasses = g('glasses', 0, glassesNames.length);
    env = g('env', 0, envNames.length);
    personality = g('personality', 0, personalityNames.length);
    intensity = g('intensity', 1, intensityNames.length);
    idleFreq = g('idleFreq', 1, idleNames.length);
    final sp = m['speed'];
    speed = sp is num ? sp.toDouble().clamp(0.6, 1.6).toDouble() : 1.0;
    eyeTracking = b('eyeTracking', true);
    welcome = b('welcome', true);
    celebrate = b('celebrate', true);
    voiceOn = b('voiceOn', true);
  }

  Future<void> ensureLoaded() async {
    if (ready || _loading) return;
    _loading = true;
    try {
      final p = await SharedPreferences.getInstance();
      final s = p.getString(_key);
      if (s != null) {
        final m = jsonDecode(s);
        if (m is Map<String, dynamic>) {
          _apply(m);
          ts = (m['ts'] as num?)?.toInt() ?? 0;
        }
      }
    } catch (e) {
      debugPrint('Character settings load failed, using defaults: $e');
      _apply(<String, dynamic>{});
    }
    ready = true;
    _loading = false;
    notifyListeners();
    _syncDown();
  }

  /// Pulls newer settings from the account (another device saved them), or retries a failed save.
  Future<void> _syncDown() async {
    try {
      final db = Supabase.instance.client;
      final uid = db.auth.currentUser?.id;
      if (uid == null) return;
      final p = await SharedPreferences.getInstance();
      if (p.getBool(_dirtyKey) ?? false) {
        await _push();
        return;
      }
      final row = await db.from('character_settings').select('data').eq('user_id', uid).maybeSingle();
      if (row == null || editing) return;
      final d = Map<String, dynamic>.from(row['data'] as Map);
      final rts = (d['ts'] as num?)?.toInt() ?? 0;
      if (rts > ts) {
        _apply(d);
        ts = rts;
        await p.setString(_key, jsonEncode(toJson()));
        notifyListeners();
      }
    } catch (e) {
      debugPrint('Character settings sync skipped: $e');
    }
  }

  Future<CharSave> save() async {
    ts = DateTime.now().millisecondsSinceEpoch;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(_key, jsonEncode(toJson()));
    } catch (e) {
      debugPrint('Character settings save failed: $e');
      return CharSave.failed;
    }
    return await _push() ? CharSave.synced : CharSave.local;
  }

  Future<bool> _push() async {
    SharedPreferences? p;
    try {
      p = await SharedPreferences.getInstance();
      final db = Supabase.instance.client;
      final uid = db.auth.currentUser?.id;
      if (uid == null) {
        await p.setBool(_dirtyKey, true);
        return false;
      }
      await db.from('character_settings').upsert({
        'user_id': uid,
        'data': toJson(),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      });
      await p.setBool(_dirtyKey, false);
      return true;
    } catch (e) {
      debugPrint('Character settings upload failed: $e');
      try {
        await p?.setBool(_dirtyKey, true);
      } catch (_) {}
      return false;
    }
  }
}