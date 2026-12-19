import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../state/char_style.dart';
import '../theme.dart';
import 'character.dart';
import 'motion.dart';
import 'motion5.dart';

bool _studioOpen = false;

Future<void> openCharacterStudio(BuildContext context) async {
  if (_studioOpen) return;
  _studioOpen = true;
  try {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CharacterStudio()));
  } finally {
    _studioOpen = false;
  }
}

/// Backdrop behind the character. Drawn once, never animated, so it costs almost nothing.
class CharEnvironment extends StatelessWidget {
  final Widget child;
  final double radius;
  const CharEnvironment({super.key, required this.child, this.radius = 16});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return ListenableBuilder(
      listenable: CharStyle.i,
      builder: (context, _) {
        final st = CharStyle.i;
        return ClipRRect(
          borderRadius: BorderRadius.circular(radius),
          clipBehavior: st.env == 0 ? Clip.none : Clip.antiAlias,
          child: Stack(children: [
            Positioned.fill(child: RepaintBoundary(child: CustomPaint(painter: _EnvPainter(st.env, dark, st.accent)))),
            child,
          ]),
        );
      },
    );
  }
}

/// The character with its chosen environment. Waits for saved settings before it appears.
class CharStage extends StatelessWidget {
  final double size;
  final bool greet;
  const CharStage({super.key, this.size = 84, this.greet = false});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: CharStyle.i,
      builder: (context, _) {
        final st = CharStyle.i;
        st.ensureLoaded();
        if (!st.ready) return SizedBox(width: size, height: size);
        return SizedBox(
          width: size,
          height: size,
          child: CharEnvironment(radius: size * 0.2, child: AssistantCharacter(size: size, greet: greet)),
        );
      },
    );
  }
}

class _EnvPainter extends CustomPainter {
  final int env;
  final bool dark;
  final Color accent;
  _EnvPainter(this.env, this.dark, this.accent);

  @override
  void paint(Canvas c, Size s) {
    if (env == 0) return;
    final w = s.width, h = s.height;
    final r = Offset.zero & s;
    Paint grad(List<Color> cs) => Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: cs).createShader(r);

    switch (env) {
      case 1:
        {
          c.drawRect(r, grad(dark ? const [Color(0xFF2A2420), Color(0xFF1A1613)] : const [Color(0xFFF8F3ED), Color(0xFFE8DED2)]));
          c.drawOval(Rect.fromCenter(center: Offset(w / 2, h * 0.9), width: w * 0.85, height: h * 0.18), Paint()..color = Colors.black.withValues(alpha: dark ? 0.35 : 0.08));
        }
        break;
      case 2:
        {
          c.drawRect(r, grad(const [Color(0xFF160B05), Color(0xFF38190A)]));
          final mid = Offset(w / 2, h * 0.55);
          c.drawCircle(mid, w * 0.55, Paint()..shader = RadialGradient(colors: [accent.withValues(alpha: 0.4), accent.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: mid, radius: w * 0.55)));
          final line = Paint()
            ..color = accent.withValues(alpha: 0.35)
            ..strokeWidth = 1;
          final hy = h * 0.74;
          for (var i = -5; i <= 5; i++) {
            c.drawLine(Offset(w / 2 + i * w * 0.05, hy), Offset(w / 2 + i * w * 0.2, h), line);
          }
          for (var k = 1; k <= 4; k++) {
            final y = hy + (h - hy) * (k / 4) * (k / 4);
            c.drawLine(Offset(0, y), Offset(w, y), line);
          }
          c.drawLine(Offset(0, hy), Offset(w, hy), Paint()
            ..color = accent.withValues(alpha: 0.7)
            ..strokeWidth = 1.4);
        }
        break;
      case 3:
        {
          c.drawRect(r, grad(dark ? const [Color(0xFF2B2622), Color(0xFF211D1A)] : const [Color(0xFFF4EFE8), Color(0xFFEAE3DA)]));
          final win = RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.66, h * 0.1, w * 0.24, h * 0.34), Radius.circular(w * 0.02));
          final glass = dark ? const Color(0xFF3B4A66) : const Color(0xFFCFE8F7);
          final frame = dark ? const Color(0xFF6B5B4B) : const Color(0xFFFFFFFF);
          c.drawRRect(win, Paint()..color = glass);
          final fp = Paint()
            ..color = frame
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2;
          c.drawRRect(win, fp);
          c.drawLine(Offset(w * 0.78, h * 0.1), Offset(w * 0.78, h * 0.44), fp);
          c.drawLine(Offset(w * 0.66, h * 0.27), Offset(w * 0.9, h * 0.27), fp);
          c.drawRect(Rect.fromLTWH(0, h * 0.8, w, h * 0.2), Paint()..color = dark ? const Color(0xFF6B4E33) : const Color(0xFFB98A5B));
          c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.08, h * 0.68, w * 0.1, h * 0.12), Radius.circular(w * 0.015)), Paint()..color = const Color(0xFFC8553D));
          final leaf = Paint()..color = const Color(0xFF3E9B5B);
          c.drawCircle(Offset(w * 0.13, h * 0.62), w * 0.05, leaf);
          c.drawCircle(Offset(w * 0.09, h * 0.66), w * 0.035, leaf);
          c.drawCircle(Offset(w * 0.17, h * 0.66), w * 0.035, leaf);
        }
        break;
      case 4:
        {
          c.drawRect(r, grad(const [Color(0xFF0B1026), Color(0xFF1D2447)]));
          final rnd = math.Random(11);
          for (var i = 0; i < 26; i++) {
            c.drawCircle(Offset(rnd.nextDouble() * w, rnd.nextDouble() * h * 0.7), 0.6 + rnd.nextDouble() * 1.1, Paint()..color = Colors.white.withValues(alpha: 0.4 + rnd.nextDouble() * 0.5));
          }
          c.drawCircle(Offset(w * 0.82, h * 0.2), w * 0.07, Paint()..color = const Color(0xFFF6E7B4));
          c.drawCircle(Offset(w * 0.845, h * 0.19), w * 0.065, Paint()..color = const Color(0xFF121935));
          c.drawOval(Rect.fromCenter(center: Offset(w / 2, h * 0.9), width: w * 0.8, height: h * 0.16), Paint()..color = Colors.black.withValues(alpha: 0.35));
        }
        break;
      case 5:
        {
          c.drawRect(r, grad(dark ? const [Color(0xFF3A2A12), Color(0xFF5A3A10)] : const [Color(0xFFFFF1D6), Color(0xFFFFD9A0)]));
          final cx = w / 2, cy = h * 0.55;
          for (var i = 0; i < 12; i++) {
            final a0 = i * math.pi / 6, a1 = a0 + math.pi / 12;
            final p = Path()
              ..moveTo(cx, cy)
              ..lineTo(cx + math.cos(a0) * w, cy + math.sin(a0) * w)
              ..lineTo(cx + math.cos(a1) * w, cy + math.sin(a1) * w)
              ..close();
            c.drawPath(p, Paint()..color = accent.withValues(alpha: 0.08));
          }
          final rnd = math.Random(5);
          final cols = <Color>[accent, const Color(0xFFF4B400), const Color(0xFFE63946), const Color(0xFF2F80ED), const Color(0xFF14A38B)];
          for (var i = 0; i < 28; i++) {
            c.save();
            c.translate(rnd.nextDouble() * w, rnd.nextDouble() * h * 0.85);
            c.rotate(rnd.nextDouble() * 3);
            c.drawRect(Rect.fromCenter(center: Offset.zero, width: 3 + rnd.nextDouble() * 3, height: 2), Paint()..color = cols[i % cols.length].withValues(alpha: 0.85));
            c.restore();
          }
        }
        break;
    }
  }

  @override
  bool shouldRepaint(covariant _EnvPainter old) => old.env != env || old.dark != dark || old.accent != accent;
}

class CharacterStudio extends StatefulWidget {
  const CharacterStudio({super.key});
  @override
  State<CharacterStudio> createState() => _CharacterStudioState();
}

class _CharacterStudioState extends State<CharacterStudio> {
  late Map<String, dynamic> _snap;
  late String _sig;
  bool _saving = false;
  double _yaw = 0, _pitch = 0;
  Timer? _demoTimer;

  @override
  void initState() {
    super.initState();
    final st = CharStyle.i;
    st.editing = true;
    _snap = st.snapshot();
    _sig = st.signature;
  }

  @override
  void dispose() {
    _demoTimer?.cancel();
    CharStyle.i.editing = false;
    final bus = CharacterBus.i;
    Future.microtask(() {
      bus.setDrag(null, null);
      bus.setSpeaking(false);
      bus.setListening(false);
      bus.setThinking(false);
    });
    super.dispose();
  }

  void _resetView() {
    _yaw = 0;
    _pitch = 0;
    CharacterBus.i.setDrag(null, null);
  }

  void _demo(CharMood m) {
    final bus = CharacterBus.i;
    _demoTimer?.cancel();
    bus.setSpeaking(false);
    bus.setListening(false);
    bus.setThinking(false);
    switch (m) {
      case CharMood.speaking:
        bus.setSpeaking(true, text: 'Hello! I am your DAYTIM assistant. Ready when you are.');
        _demoTimer = Timer(const Duration(seconds: 3), () => bus.setSpeaking(false));
        break;
      case CharMood.listening:
        bus.setListening(true);
        _demoTimer = Timer(const Duration(seconds: 3), () => bus.setListening(false));
        break;
      case CharMood.thinking:
        bus.setThinking(true);
        _demoTimer = Timer(const Duration(milliseconds: 2200), () => bus.setThinking(false));
        break;
      default:
        bus.react(m, force: true);
    }
  }

  Future<bool?> _confirmDiscard() => showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Discard changes?'),
          content: const Text('Your character changes have not been saved.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep editing')),
            TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Discard')),
          ],
        ),
      );

  Future<void> _save() async {
    setState(() => _saving = true);
    final r = await CharStyle.i.save();
    if (!mounted) return;
    setState(() {
      _saving = false;
      if (r != CharSave.failed) {
        _snap = CharStyle.i.snapshot();
        _sig = CharStyle.i.signature;
      }
    });
    final msg = r == CharSave.synced
        ? 'Saved to your account'
        : r == CharSave.local
            ? 'Saved on this device. It will sync when your account is reachable.'
            : 'Could not save. Your changes are still here, try again.';
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Widget _section(BuildContext context, String title, Widget child) {
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: serif(context, size: 17)),
        const SizedBox(height: 8),
        child,
      ]),
    );
  }

  Widget _label(Palette p, String t) => Padding(
        padding: const EdgeInsets.only(top: 10, bottom: 4),
        child: Text(t, style: TextStyle(color: p.muted, fontSize: 12, fontWeight: FontWeight.w700)),
      );

  Widget _chips(List<String> labels, int sel, void Function(int) on) {
    return Wrap(spacing: 8, runSpacing: 2, children: [
      for (var i = 0; i < labels.length; i++)
        ChoiceChip(
          label: Text(labels[i]),
          selected: sel == i,
          selectedColor: DT.accent.withValues(alpha: 0.25),
          onSelected: (_) => on(i),
        ),
    ]);
  }

  Widget _swatches(Palette p, List<String> names, List<List<Color>> fills, int sel, void Function(int) on) {
    return Wrap(spacing: 14, runSpacing: 10, children: [
      for (var i = 0; i < fills.length; i++)
        GestureDetector(
          onTap: () => on(i),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: fills[i].length == 1 ? fills[i][0] : null,
                gradient: fills[i].length == 1
                    ? null
                    : LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [fills[i][0], fills[i][0], fills[i][1], fills[i][1]], stops: const [0, 0.5, 0.5, 1]),
                border: Border.all(color: sel == i ? DT.accent : p.muted.withValues(alpha: 0.4), width: sel == i ? 3 : 1),
              ),
            ),
            const SizedBox(height: 4),
            Text(names[i], style: TextStyle(fontSize: 11, color: p.muted)),
          ]),
        ),
    ]);
  }

  Widget _stage(Palette p) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onPanUpdate: (d) {
        _yaw = (_yaw + d.delta.dx / 90).clamp(-1.0, 1.0).toDouble();
        _pitch = (_pitch + d.delta.dy / 180).clamp(-0.6, 0.6).toDouble();
        CharacterBus.i.setDrag(_yaw, _pitch);
      },
      onDoubleTap: _resetView,
      child: Stack(children: [
        const CharEnvironment(
          radius: 20,
          child: SizedBox(height: 250, width: double.infinity, child: Center(child: AssistantCharacter(size: 220))),
        ),
        Positioned(left: 14, bottom: 10, child: Text('Drag to rotate, double-tap to reset', style: TextStyle(color: p.muted, fontSize: 11))),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return ListenableBuilder(
      listenable: CharStyle.i,
      builder: (context, _) {
        final st = CharStyle.i;
        final dirty = st.signature != _sig;
        return PopScope(
          canPop: !dirty,
          onPopInvokedWithResult: (didPop, _) async {
            if (didPop) return;
            final discard = await _confirmDiscard();
            if (discard == true) {
              st.restore(_snap);
              if (mounted) Navigator.of(context).pop();
            }
          },
          child: Scaffold(
            appBar: AppBar(title: const Text('Character Studio')),
            body: Column(children: [
              Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 8), child: _stage(p)),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  children: [
                    if (motionReduced(context))
                      Text('Reduce Motion is on, so the character stays still. You can still rotate it.', style: TextStyle(color: p.muted, fontSize: 12)),
                    _section(
                      context,
                      'Theme',
                      _swatches(p, [for (final x in CharStyle.palettes) x.name], [for (final x in CharStyle.palettes) [x.light, x.accent ?? DT.accent]], st.palette, (i) => st.update(() => st.palette = i)),
                    ),
                    _section(
                      context,
                      'Eyes',
                      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        _swatches(p, CharStyle.eyeColorNames, [for (final e in CharStyle.eyeColors) [e ?? st.accent]], st.eyeColor, (i) => st.update(() => st.eyeColor = i)),
                        const SizedBox(height: 12),
                        _chips(CharStyle.eyeStyleNames, st.eyeStyle, (i) => st.update(() => st.eyeStyle = i)),
                      ]),
                    ),
                    _section(context, 'Head', _chips(CharStyle.headNames, st.head, (i) => st.update(() => st.head = i))),
                    _section(context, 'Outfit', _chips(CharStyle.outfitNames, st.outfit, (i) => st.update(() => st.outfit = i))),
                    _section(
                      context,
                      'Accessories',
                      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        _label(p, 'Hat'),
                        _chips(CharStyle.hatNames, st.hat, (i) => st.update(() => st.hat = i)),
                        _label(p, 'Glasses'),
                        _chips(CharStyle.glassesNames, st.glasses, (i) => st.update(() => st.glasses = i)),
                      ]),
                    ),
                    _section(
                      context,
                      'Personality',
                      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        _chips(CharStyle.personalityNames, st.personality, (i) => st.update(() => st.personality = i)),
                        const SizedBox(height: 6),
                        Text(CharStyle.personalityNotes[st.personality], style: TextStyle(color: p.muted, fontSize: 12)),
                      ]),
                    ),
                    _section(
                      context,
                      'Animation',
                      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        _label(p, 'Intensity'),
                        _chips(CharStyle.intensityNames, st.intensity, (i) => st.update(() => st.intensity = i)),
                        _label(p, 'Movement speed'),
                        Slider(
                          value: st.speed,
                          min: 0.6,
                          max: 1.6,
                          divisions: 10,
                          label: '${st.speed.toStringAsFixed(1)}x',
                          activeColor: DT.accent,
                          onChanged: (v) => st.update(() => st.speed = v),
                        ),
                        _label(p, 'Idle animations'),
                        _chips(CharStyle.idleNames, st.idleFreq, (i) => st.update(() => st.idleFreq = i)),
                        SwitchListTile(contentPadding: EdgeInsets.zero, value: st.eyeTracking, activeColor: DT.accent, onChanged: (v) => st.update(() => st.eyeTracking = v), title: const Text('Eyes follow cursor or touch')),
                        SwitchListTile(contentPadding: EdgeInsets.zero, value: st.welcome, activeColor: DT.accent, onChanged: (v) => st.update(() => st.welcome = v), title: const Text('Welcome animation')),
                        SwitchListTile(contentPadding: EdgeInsets.zero, value: st.celebrate, activeColor: DT.accent, onChanged: (v) => st.update(() => st.celebrate = v), title: const Text('Celebration animations')),
                      ]),
                    ),
                    _section(
                      context,
                      'Voice',
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        value: st.voiceOn,
                        activeColor: DT.accent,
                        onChanged: (v) => st.update(() => st.voiceOn = v),
                        title: const Text('Voice replies'),
                        subtitle: Text('Lets the assistant speak its answers', style: TextStyle(color: p.muted, fontSize: 12)),
                      ),
                    ),
                    _section(context, 'Environment', _chips(CharStyle.envNames, st.env, (i) => st.update(() => st.env = i))),
                    _section(
                      context,
                      'Preview expressions',
                      Wrap(spacing: 8, runSpacing: 4, children: [
                        for (final m in CharMood.values.where((m) => m != CharMood.idle))
                          ActionChip(label: Text(m.name[0].toUpperCase() + m.name.substring(1)), onPressed: () => _demo(m)),
                      ]),
                    ),
                  ],
                ),
              ),
            ]),
            bottomNavigationBar: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: Row(children: [
                  Expanded(child: OutlinedButton.icon(onPressed: () => st.update(st.resetAppearance), icon: const Icon(Icons.restart_alt), label: const Text('Reset look'))),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: FilledButton.icon(
                      onPressed: (_saving || !dirty) ? null : _save,
                      icon: const Icon(Icons.check),
                      label: Text(_saving ? 'Saving...' : 'Save'),
                      style: FilledButton.styleFrom(backgroundColor: DT.accent, foregroundColor: Colors.white),
                    ),
                  ),
                ]),
              ),
            ),
          ),
        );
      },
    );
  }
}