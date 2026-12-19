import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../theme.dart';
import 'common.dart';

enum MotionSpeed { slow, normal, fast }
enum MotionIntensity { subtle, balanced, expressive }
enum MotionStyle { zoom, fade, slide, mixed }

/// The user's motion choices. Saved on the phone.
class MotionPrefs extends ChangeNotifier {
  MotionPrefs._();
  static final MotionPrefs i = MotionPrefs._();

  MotionSpeed speed = MotionSpeed.normal;
  MotionIntensity intensity = MotionIntensity.balanced;
  MotionStyle style = MotionStyle.zoom;
  bool smart = true;
  bool character = true;

  bool _pressure = false;
  int _slow = 0;
  bool _watching = false;

  /// True when Smart Motion is on and the device is struggling.
  bool get pressured => smart && _pressure;

  /// Multiply any duration by this.
  double get speedFactor {
    final base = speed == MotionSpeed.slow ? 1.5 : (speed == MotionSpeed.fast ? 0.65 : 1.0);
    return pressured ? base * 0.6 : base;
  }

  /// 0.5 subtle, 1 balanced, 1.4 expressive. Falls to 0.5 under pressure.
  double get amount {
    final base = intensity == MotionIntensity.subtle ? 0.5 : (intensity == MotionIntensity.expressive ? 1.4 : 1.0);
    return pressured ? 0.5 : base;
  }

  Duration scale(int ms) => Duration(milliseconds: (ms * speedFactor).round());

  Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      speed = MotionSpeed.values[(p.getInt('motion_speed') ?? 1).clamp(0, 2)];
      intensity = MotionIntensity.values[(p.getInt('motion_intensity') ?? 1).clamp(0, 2)];
      style = MotionStyle.values[(p.getInt('motion_style') ?? 0).clamp(0, 3)];
      smart = p.getBool('motion_smart') ?? true;
      character = p.getBool('motion_character') ?? true;
      notifyListeners();
    } catch (_) {}
  }

  Future<void> _save() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setInt('motion_speed', speed.index);
      await p.setInt('motion_intensity', intensity.index);
      await p.setInt('motion_style', style.index);
      await p.setBool('motion_smart', smart);
      await p.setBool('motion_character', character);
    } catch (_) {}
  }

  void setSpeed(MotionSpeed v) { speed = v; notifyListeners(); _save(); }
  void setIntensity(MotionIntensity v) { intensity = v; notifyListeners(); _save(); }
  void setStyle(MotionStyle v) { style = v; notifyListeners(); _save(); }
  void setSmart(bool v) { smart = v; notifyListeners(); _save(); }
  void setCharacter(bool v) { character = v; notifyListeners(); _save(); }

  /// Watches frame times. Many slow frames in a row turns on pressure mode.
  void startWatching() {
    if (_watching) return;
    _watching = true;
    SchedulerBinding.instance.addTimingsCallback((timings) {
      for (final t in timings) {
        if (t.totalSpan.inMilliseconds > 32) {
          if (_slow < 20) _slow++;
        } else if (_slow > 0) {
          _slow--;
        }
      }
      final p = _slow >= 8;
      if (p != _pressure) {
        _pressure = p;
        notifyListeners();
      }
    });
  }
}

class MotionSettingsPage extends StatelessWidget {
  const MotionSettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Motion')),
      body: ListView(padding: const EdgeInsets.all(16), children: const [MotionSettingsCard()]),
    );
  }
}

class MotionSettingsCard extends StatelessWidget {
  const MotionSettingsCard({super.key});

  Widget _group<T>(BuildContext context, String title, String hint, List<(String, T)> items, T current, void Function(T) onPick) {
    final p = Palette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
        const SizedBox(height: 2),
        Text(hint, style: TextStyle(color: p.muted, fontSize: 12)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final it in items)
            ChoiceChip(
              label: Text(it.$1),
              selected: it.$2 == current,
              onSelected: (_) => onPick(it.$2),
              selectedColor: DT.accent.withValues(alpha: .2),
              shape: const StadiumBorder(),
              showCheckmark: false,
            ),
        ]),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return ListenableBuilder(
      listenable: MotionPrefs.i,
      builder: (context, _) {
        final m = MotionPrefs.i;
        return DTCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _group<MotionSpeed>(context, 'Animation speed', 'How fast animations play', const [('Slow', MotionSpeed.slow), ('Normal', MotionSpeed.normal), ('Fast', MotionSpeed.fast)], m.speed, m.setSpeed),
            _group<MotionIntensity>(context, 'Intensity', 'How much things move', const [('Subtle', MotionIntensity.subtle), ('Balanced', MotionIntensity.balanced), ('Expressive', MotionIntensity.expressive)], m.intensity, m.setIntensity),
            _group<MotionStyle>(context, 'Page transition style', 'How pages open and close', const [('Zoom', MotionStyle.zoom), ('Fade', MotionStyle.fade), ('Slide', MotionStyle.slide), ('Mixed', MotionStyle.mixed)], m.style, m.setStyle),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: m.character,
              activeColor: DT.accent,
              onChanged: m.setCharacter,
              title: const Text('Assistant character', style: TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('Shows the small DAYTIM assistant on Today', style: TextStyle(color: p.muted, fontSize: 12)),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: m.smart,
              activeColor: DT.accent,
              onChanged: m.setSmart,
              title: const Text('Smart Motion', style: TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(m.pressured ? 'Your device is busy, so animations are reduced right now.' : 'Uses fewer animations when your device is struggling.', style: TextStyle(color: p.muted, fontSize: 12)),
            ),
          ]),
        );
      },
    );
  }
}