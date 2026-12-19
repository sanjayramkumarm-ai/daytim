import 'dart:math' as math;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:provider/provider.dart';
import '../services/voice_service.dart';
import '../state/app_state.dart';
import '../theme.dart';
import 'common.dart';
import 'create_sheet.dart';
import 'motion.dart';
import 'motion5.dart';

enum CharMood { idle, happy, excited, concerned, curious }

/// Anything in the app can tell the character how to react:
/// CharacterBus.i.react(CharMood.happy)
class CharacterBus extends ChangeNotifier {
  CharacterBus._();
  static final CharacterBus i = CharacterBus._();
  CharMood mood = CharMood.idle;
  DateTime moodAt = DateTime(2000);
  bool speaking = false;

  void react(CharMood m) {
    mood = m;
    moodAt = DateTime.now();
    notifyListeners();
  }

  void setSpeaking(bool v) {
    if (speaking == v) return;
    speaking = v;
    notifyListeners();
  }
}

class _Face {
  double t = 0, gx = 0, gy = 0, hx = 0, hy = 0, blink = 0, smile = 0.5, squint = 0, brow = 0, browUp = 0;
  double mouth = 0, bounce = 0, bounceAmp = 0, arm = 0, armL = 0, wave = 0, tilt = 0, breath = 0;
}

class AssistantCharacter extends StatefulWidget {
  final double size;
  final bool greet;
  const AssistantCharacter({super.key, this.size = 84, this.greet = false});
  @override
  State<AssistantCharacter> createState() => _AssistantCharacterState();
}

class _AssistantCharacterState extends State<AssistantCharacter> with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static bool _greeted = false;
  static final math.Random _rnd = math.Random();

  final _Face _f = _Face();
  final ValueNotifier<int> _repaint = ValueNotifier<int>(0);
  late final Ticker _ticker = createTicker(_onTick);
  Duration _lastEl = Duration.zero;
  bool _resumed = true, _reduced = false, _routed = false;
  double _tx = 0, _ty = 0, _glx = 0, _gly = 0, _nextGlance = 1, _nextBlink = 2, _blinkT = -1, _waveUntil = 0, _moodUntil = 0;
  DateTime _lastPointer = DateTime(2000);
  CharMood _mood = CharMood.idle;
  bool _speaking = false, _wasSpeaking = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final b = CharacterBus.i;
    b.addListener(_onBus);
    _speaking = b.speaking;
    if (widget.greet && !_greeted) {
      _greeted = true;
      _mood = CharMood.happy;
      _moodUntil = 2.6;
      _waveUntil = 2.6;
    } else if (DateTime.now().difference(b.moodAt).inSeconds < 8) {
      _mood = b.mood;
      _moodUntil = 3.0;
    }
    _step(0.016, snap: true);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = motionReduced(context);
    if (!_ticker.isActive) {
      _step(0.016, snap: true);
      _repaint.value++;
    }
    _sync();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _resumed = state == AppLifecycleState.resumed;
    _sync();
  }

  void _sync() {
    final run = !_reduced && _resumed;
    if (run && !_ticker.isActive) {
      _lastEl = Duration.zero;
      _ticker.start();
      if (!_routed) {
        GestureBinding.instance.pointerRouter.addGlobalRoute(_onPointer);
        _routed = true;
      }
    } else if (!run && _ticker.isActive) {
      _ticker.stop();
      if (_routed) {
        GestureBinding.instance.pointerRouter.removeGlobalRoute(_onPointer);
        _routed = false;
      }
    }
  }

  void _onBus() {
    final b = CharacterBus.i;
    _speaking = b.speaking;
    if (DateTime.now().difference(b.moodAt).inMilliseconds < 500) {
      _mood = b.mood;
      _moodUntil = _f.t + 3.0;
    }
    if (!_ticker.isActive) {
      _step(0.016, snap: true);
      _repaint.value++;
    }
  }

  void _onPointer(PointerEvent e) {
    if (e is! PointerHoverEvent && e is! PointerMoveEvent && e is! PointerDownEvent) return;
    if (!mounted) return;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return;
    final c = box.localToGlobal(box.size.center(Offset.zero));
    final d = e.position - c;
    final reach = math.max(220.0, box.size.width * 3);
    _tx = (d.dx / reach).clamp(-1.0, 1.0).toDouble();
    _ty = (d.dy / reach).clamp(-1.0, 1.0).toDouble();
    _lastPointer = DateTime.now();
  }

  void _onTick(Duration el) {
    final dt0 = (el - _lastEl).inMicroseconds / 1000000.0;
    if (MotionPrefs.i.pressured && dt0 < 0.06) return;
    _lastEl = el;
    _step(dt0.clamp(0.0, 0.1).toDouble());
    _repaint.value++;
  }

  void _step(double dt, {bool snap = false}) {
    final f = _f;
    f.t += dt;
    final t = f.t;
    final k = snap ? 1.0 : 1 - math.exp(-dt * 8);
    final kEye = snap ? 1.0 : 1 - math.exp(-dt * 7);
    final kHead = snap ? 1.0 : 1 - math.exp(-dt * 3.5);

    // Where to look: the pointer while it is moving, otherwise small random glances.
    final live = !_reduced && DateTime.now().difference(_lastPointer).inMilliseconds < 2500;
    if (t >= _nextGlance) {
      _glx = (_rnd.nextDouble() - 0.5) * 0.8;
      _gly = (_rnd.nextDouble() - 0.5) * 0.4;
      _nextGlance = t + 1.5 + _rnd.nextDouble() * 3;
    }
    final tx = _reduced ? 0.0 : (live ? _tx : _glx);
    final ty = _reduced ? 0.0 : (live ? _ty : _gly);
    f.gx += (tx - f.gx) * kEye;
    f.gy += (ty - f.gy) * kEye;
    f.hx += ((live ? _tx : 0.0) - f.hx) * kHead;
    f.hy += ((live ? _ty : 0.0) - f.hy) * kHead;

    // Blinking at random intervals.
    if (_reduced) {
      f.blink = 0;
    } else {
      if (_blinkT < 0 && t >= _nextBlink) _blinkT = 0;
      if (_blinkT >= 0) {
        _blinkT += dt;
        f.blink = math.sin(math.pi * (_blinkT / 0.18)).clamp(0.0, 1.0).toDouble();
        if (_blinkT >= 0.18) {
          _blinkT = -1;
          f.blink = 0;
          _nextBlink = t + 2 + _rnd.nextDouble() * 4;
        }
      }
    }

    // Expression for the current mood.
    final m = _reduced ? CharMood.idle : (t < _moodUntil ? _mood : CharMood.idle);
    double smile = 0.5, squint = 0, brow = 0, browUp = 0, open = 0, amp = 0, armR = 0, armL = 0, tilt = 0;
    switch (m) {
      case CharMood.happy:
        smile = 1;
        squint = 0.85;
        open = 0.15;
        amp = 3;
        break;
      case CharMood.excited:
        smile = 1;
        squint = 0.5;
        open = 0.6;
        amp = 7;
        armR = 1;
        armL = 1;
        break;
      case CharMood.concerned:
        smile = -0.55;
        brow = 1;
        break;
      case CharMood.curious:
        smile = 0.15;
        browUp = 1;
        open = 0.25;
        tilt = 0.12;
        break;
      case CharMood.idle:
        break;
    }
    if (!_reduced && t < _waveUntil) armR = 1;
    if (_speaking) smile = math.max(smile, 0.6);

    f.smile += (smile - f.smile) * k;
    f.squint += (squint - f.squint) * k;
    f.brow += (brow - f.brow) * k;
    f.browUp += (browUp - f.browUp) * k;
    f.arm += (armR - f.arm) * k;
    f.armL += (armL - f.armL) * k;
    f.tilt += (tilt - f.tilt) * k;
    f.bounceAmp += (amp - f.bounceAmp) * k;
    f.bounce = _reduced ? 0 : -f.bounceAmp * math.sin(t * 10).abs();
    f.breath = _reduced ? 0 : math.sin(t * 1.8);
    f.wave = (!_reduced && t < _waveUntil) ? math.sin(t * 14) * 0.35 * f.arm : 0;

    // Mouth: moves while DAYTIM speaks, snaps shut the moment speech ends.
    if (_speaking) {
      f.mouth = _reduced ? 0.3 : 0.12 + 0.7 * (math.sin(t * 13) * math.sin(t * 5.3)).abs();
      _wasSpeaking = true;
    } else if (_wasSpeaking) {
      f.mouth = open;
      _wasSpeaking = false;
    } else {
      f.mouth += (open - f.mouth) * k;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    CharacterBus.i.removeListener(_onBus);
    if (_routed) GestureBinding.instance.pointerRouter.removeGlobalRoute(_onPointer);
    _ticker.dispose();
    _repaint.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    return Semantics(
      label: 'DAYTIM assistant character',
      child: ExcludeSemantics(
        child: RepaintBoundary(
          child: SizedBox(width: s, height: s, child: CustomPaint(painter: _CharPainter(_f, _repaint))),
        ),
      ),
    );
  }
}

class _CharPainter extends CustomPainter {
  final _Face f;
  _CharPainter(this.f, Listenable repaint) : super(repaint: repaint);

  static const _dark = Color(0xFF1C1612);
  static const _mid = Color(0xFF3A2E25);
  static const _plate = Color(0xFF0F0C0A);
  static const _white = Color(0xFFFAF5EF);

  @override
  void paint(Canvas c, Size size) {
    final orange = DT.accent;
    c.save();
    c.scale(size.width / 100);

    // soft glow behind
    final glowRect = Rect.fromCircle(center: const Offset(50, 50), radius: 48);
    c.drawCircle(const Offset(50, 50), 48, Paint()..shader = RadialGradient(colors: [orange.withValues(alpha: 0.22), orange.withValues(alpha: 0)]).createShader(glowRect));

    // body, breathing
    c.save();
    c.translate(50, 100);
    c.scale(1 + 0.015 * f.breath);
    c.translate(-50, -100);
    final body = RRect.fromRectAndRadius(const Rect.fromLTRB(26, 72, 74, 104), const Radius.circular(16));
    c.drawRRect(body, Paint()..color = _mid);
    c.drawRRect(body, Paint()..color = orange.withValues(alpha: 0.5)..style = PaintingStyle.stroke..strokeWidth = 1.2);
    c.drawCircle(const Offset(50, 86), 3.5, Paint()..color = orange);
    c.restore();

    // arms
    void arm(Offset shoulder, double side, double raise, double wave) {
      final a = 0.35 + raise * 2.3 + wave;
      final hand = shoulder + Offset(side * math.sin(a) * 19, math.cos(a) * 19);
      c.drawLine(shoulder, hand, Paint()..color = _mid..strokeWidth = 5..strokeCap = StrokeCap.round);
      c.drawCircle(hand, 4, Paint()..color = orange);
    }

    arm(const Offset(70, 80), 1, f.arm, f.wave);
    arm(const Offset(30, 80), -1, f.armL, 0);

    // head: bounces, tilts and turns a little
    c.save();
    c.translate(50, 44 + f.bounce - 1.2 * f.breath);
    c.rotate(f.hx * 0.07 + f.tilt);
    c.translate(-50, -44);

    final ax = 50 + f.hx * 3;
    c.drawLine(const Offset(50, 20), Offset(ax, 11), Paint()..color = _mid..strokeWidth = 1.6..strokeCap = StrokeCap.round);
    c.drawCircle(Offset(ax, 10.5), 5, Paint()..color = orange.withValues(alpha: 0.3));
    c.drawCircle(Offset(ax, 10.5), 3.2, Paint()..color = orange);

    c.drawCircle(const Offset(21, 44), 3.2, Paint()..color = orange.withValues(alpha: 0.8));
    c.drawCircle(const Offset(79, 44), 3.2, Paint()..color = orange.withValues(alpha: 0.8));

    final headRect = Rect.fromCenter(center: const Offset(50, 44), width: 58, height: 50);
    final head = RRect.fromRectAndRadius(headRect, const Radius.circular(20));
    c.drawRRect(head, Paint()..shader = const RadialGradient(center: Alignment(-0.5, -0.7), radius: 1.1, colors: [Color(0xFF4A3B30), _dark]).createShader(headRect));
    c.drawRRect(head, Paint()..color = orange..style = PaintingStyle.stroke..strokeWidth = 1.8);

    // face plate moves more than the head, which gives the turning effect
    final fx = 50 + f.hx * 3.2 + f.gx * 1.2;
    final fy = 45 + f.hy * 2 + f.gy * 1.0;
    final plate = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(fx, fy), width: 46, height: 34), const Radius.circular(14));
    c.drawRRect(plate, Paint()..color = _plate);
    c.drawRRect(plate, Paint()..color = orange.withValues(alpha: 0.25)..style = PaintingStyle.stroke..strokeWidth = 0.8);

    void eye(Offset ce) {
      if (f.squint > 0.45) {
        final p = Path()
          ..moveTo(ce.dx - 4.5, ce.dy + 1.5)
          ..quadraticBezierTo(ce.dx, ce.dy - 4.5, ce.dx + 4.5, ce.dy + 1.5);
        c.drawPath(p, Paint()..color = orange..style = PaintingStyle.stroke..strokeWidth = 2.2..strokeCap = StrokeCap.round);
        return;
      }
      final h = 11.0 * (1 - f.blink) * (1 - f.squint * 0.9);
      final oval = Rect.fromCenter(center: ce, width: 9.5, height: math.max(h, 1.2));
      c.drawOval(oval, Paint()..color = _white);
      if (h > 3) {
        c.save();
        c.clipPath(Path()..addOval(oval));
        final pc = ce + Offset(f.gx * 1.8, f.gy * 2.2);
        c.drawCircle(pc, 2.8, Paint()..color = _dark);
        c.drawCircle(pc + const Offset(-0.9, -1), 0.9, Paint()..color = _white);
        c.restore();
      }
    }

    eye(Offset(fx - 10, fy - 3));
    eye(Offset(fx + 10, fy - 3));

    final bp = Paint()..color = orange.withValues(alpha: 0.75)..strokeWidth = 1.5..strokeCap = StrokeCap.round;
    final by = fy - 11;
    final innerY = by - 3.2 * f.brow;
    final outerY = by + 1.2 * f.brow;
    final rUp = 4.0 * f.browUp;
    c.drawLine(Offset(fx - 15, outerY), Offset(fx - 5, innerY), bp);
    c.drawLine(Offset(fx + 5, innerY - rUp), Offset(fx + 15, outerY - rUp), bp);

    final sm = f.smile.clamp(-1.0, 1.0).toDouble();
    final cheek = Paint()..color = orange.withValues(alpha: 0.22 * sm.clamp(0.0, 1.0).toDouble());
    c.drawCircle(Offset(fx - 17, fy + 7), 3.6, cheek);
    c.drawCircle(Offset(fx + 17, fy + 7), 3.6, cheek);

    final my = fy + 10;
    if (f.mouth > 0.08) {
      final mo = Rect.fromCenter(center: Offset(fx, my + f.mouth * 2), width: 9, height: 2 + 8 * f.mouth);
      c.drawOval(mo, Paint()..color = const Color(0xFF3A1208));
      c.drawOval(mo, Paint()..color = orange..style = PaintingStyle.stroke..strokeWidth = 1.2);
    } else {
      final p = Path()
        ..moveTo(fx - 6, my)
        ..quadraticBezierTo(fx, my + 7 * sm, fx + 6, my);
      c.drawPath(p, Paint()..color = orange..style = PaintingStyle.stroke..strokeWidth = 2.2..strokeCap = StrokeCap.round);
    }

    c.restore();
    c.restore();
  }

  @override
  bool shouldRepaint(covariant _CharPainter old) => false;
}

/// Small assistant card at the top of Today. Tap it to open the assistant panel.
class AssistantCard extends StatelessWidget {
  const AssistantCard({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: MotionPrefs.i,
      builder: (context, _) {
        if (!MotionPrefs.i.character) return const SizedBox.shrink();
        final p = Palette.of(context);
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: DTCard(
            onTap: () {
              CharacterBus.i.react(CharMood.happy);
              _openPanel(context);
            },
            padding: const EdgeInsets.fromLTRB(12, 8, 16, 8),
            child: Row(children: [
              const AssistantCharacter(size: 72, greet: true),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text('DAYTIM Assistant', style: serif(context, size: 18)),
                  const SizedBox(height: 2),
                  Text('Tap me for your day at a glance', style: TextStyle(color: p.muted, fontSize: 13)),
                ]),
              ),
              Icon(Icons.chevron_right, color: p.muted),
            ]),
          ),
        );
      },
    );
  }
}

bool _panelOpen = false;

Future<void> _openPanel(BuildContext context) async {
  if (_panelOpen) return;
  _panelOpen = true;
  final s = context.read<AppState>();
  try {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Palette.of(context).card,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => _AssistantPanel(state: s, parent: context),
    );
  } finally {
    _panelOpen = false;
  }
}

class _AssistantPanel extends StatefulWidget {
  final AppState state;
  final BuildContext parent;
  const _AssistantPanel({required this.state, required this.parent});
  @override
  State<_AssistantPanel> createState() => _AssistantPanelState();
}

class _AssistantPanelState extends State<_AssistantPanel> {
  bool _busy = false;

  String get _summary {
    final s = widget.state;
    final t = s.openTasks;
    final h = s.habitsToGo;
    final c = s.nextCountdown;
    final b = StringBuffer('You have $t open ${t == 1 ? 'task' : 'tasks'} and $h ${h == 1 ? 'habit' : 'habits'} to go today.');
    if (c != null && !c.passed) {
      b.write(' ${c.title} is ${c.daysLeft == 0 ? 'today' : 'in ${c.daysLeft} days'}.');
    }
    return b.toString();
  }

  Future<void> _speak() async {
    if (_busy) {
      CharacterBus.i.setSpeaking(false);
      await VoiceService.stop();
      if (mounted) setState(() => _busy = false);
      return;
    }
    setState(() => _busy = true);
    CharacterBus.i.setSpeaking(true);
    await VoiceService.speak(_summary);
    CharacterBus.i.setSpeaking(false);
    if (mounted) setState(() => _busy = false);
  }

  @override
  void dispose() {
    VoiceService.stop();
    Future.microtask(() => CharacterBus.i.setSpeaking(false));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const AssistantCharacter(size: 128),
          const SizedBox(height: 8),
          Text('DAYTIM Assistant', style: serif(context, size: 24)),
          const SizedBox(height: 6),
          Text(_summary, textAlign: TextAlign.center, style: TextStyle(color: p.muted, fontSize: 15, height: 1.35)),
          const SizedBox(height: 18),
          Row(children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: _speak,
                icon: Icon(_busy ? Icons.stop : Icons.volume_up_outlined),
                label: Text(_busy ? 'Stop' : 'Hear summary'),
                style: FilledButton.styleFrom(backgroundColor: DT.accent, foregroundColor: Colors.white),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  if (widget.parent.mounted) showCreateSheet(widget.parent, initial: 1);
                },
                icon: const Icon(Icons.add),
                label: const Text('New task'),
              ),
            ),
          ]),
          const SizedBox(height: 6),
          TextButton(
            onPressed: () {
              MotionPrefs.i.setCharacter(false);
              Navigator.pop(context);
            },
            child: Text('Hide character (back on in Settings > Motion)', style: TextStyle(color: p.muted, fontSize: 12)),
          ),
        ]),
      ),
    );
  }
}