import 'char_studio.dart';
import '../state/char_style.dart';
import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../services/voice_service.dart';
import '../state/app_state.dart';
import '../theme.dart';
import 'common.dart';
import 'create_sheet.dart';
import 'motion.dart';
import 'motion4.dart';
import 'motion5.dart';

enum CharMood { idle, welcome, happy, excited, concerned, curious, sad, thinking, listening, speaking, celebrating, sleeping, surprised, waving, walking, dancing, confused, encouraging }

/// Anything in the app can drive the character:
/// CharacterBus.i.react(CharMood.happy)      timed reaction (about 3 s)
/// CharacterBus.i.setSpeaking(true, text: t) mouth moves, matched to the text
/// CharacterBus.i.setListening(true)         listening pose, micLevel 0..1 drives the rings
/// CharacterBus.i.setThinking(true)          thinking pose
class CharacterBus extends ChangeNotifier {
  CharacterBus._();
  static final CharacterBus i = CharacterBus._();
  CharMood mood = CharMood.idle;
  DateTime moodAt = DateTime(2000);
  DateTime lookAt = DateTime(2000);
  bool speaking = false, listening = false, thinking = false;
  double micLevel = 0;
  String speechText = '';
  double? dragX, dragY;

  /// Character Studio drag-to-rotate. null, null returns to normal tracking.
  void setDrag(double? x, double? y) {
    dragX = x;
    dragY = y;
    notifyListeners();
  }

  CharMood? _shape(CharMood m) {
    final st = CharStyle.i;
    const big = {CharMood.excited, CharMood.celebrating, CharMood.dancing};
    switch (st.personality) {
      case 1:
        if (big.contains(m)) m = CharMood.happy;
        break;
      case 2:
        if (m == CharMood.happy) m = CharMood.encouraging;
        break;
      case 3:
        if (m == CharMood.happy) m = CharMood.excited;
        break;
      case 4:
        if (m != CharMood.concerned && m != CharMood.surprised && !big.contains(m)) return null;
        break;
    }
    if (!st.celebrate && big.contains(m)) m = CharMood.happy;
    return m;
  }

  /// Timed reaction (about 3 s). Personality and animation settings shape it.
  /// force: true skips that, for the Character Studio preview.
  void react(CharMood m0, {bool force = false}) {
    final m = force ? m0 : _shape(m0);
    if (m == null) return;
    mood = m;
    moodAt = DateTime.now();
    notifyListeners();
  }

  void lookAtUser() {
    lookAt = DateTime.now();
    notifyListeners();
  }

  void setSpeaking(bool v, {String text = ''}) {
    final t = v ? text : '';
    if (speaking == v && speechText == t) return;
    speaking = v;
    speechText = t;
    notifyListeners();
  }

  void setListening(bool v) {
    if (listening == v) return;
    listening = v;
    notifyListeners();
  }

  void setThinking(bool v) {
    if (thinking == v) return;
    thinking = v;
    notifyListeners();
  }

  void setMic(double v) => micLevel = v.clamp(0.0, 1.0).toDouble();
}

class _Face {
  double t = 0, gx = 0, gy = 0, gxL = 0, gyL = 0, gxR = 0, gyR = 0, hx = 0, hy = 0, blink = 0;
  double smile = 0.5, squint = 0, eyeOpen = 1, brL = 0, brR = 0, brTilt = 0, mouth = 0;
  double bounce = 0, bounceAmp = 0, bob = 0, armR = 0, armL = 0, wave = 0, swing = 0, phase = 0, stepAmp = 0;
  double headTilt = 0, lean = 0, sway = 0, swayAmp = 0, sparkle = 0, zz = 0, dots = 0, listen = 0, mic = 0, breath = 0, antenna = 0;
  double nod = 0, nodAmp = 0, shift = 0, shoulder = 0, gesture = 0, gestAmp = 0, smirk = 0, act = 0;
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
  bool _speaking = false, _listening = false, _thinking = false, _wasSpeaking = false, _wasAsleep = false;
  double _tx = 0, _ty = 0, _glx = 0, _gly = 0, _jl = 0, _jr = 0, _nextGlance = 1, _nextBlink = 2, _blinkT = -1;
  double _moodUntil = 0, _nextTilt = 6, _tiltUntil = 0, _tiltDir = 1, _speakStart = 0;
  double _msx = 0, _nextMicro = 1;
  DateTime _lastPointer = DateTime(2000);
  DateTime _lastActivity = DateTime.now();
  CharMood _mood = CharMood.idle;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final b = CharacterBus.i;
    b.addListener(_onBus);
    CharStyle.i.addListener(_onStyle);
    HardwareKeyboard.instance.addHandler(_onKey);
    _speaking = b.speaking;
    _listening = b.listening;
    _thinking = b.thinking;
    if (widget.greet && !_greeted && CharStyle.i.welcome && CharStyle.i.personality != 4) {
      _greeted = true;
      _mood = CharMood.welcome;
      _moodUntil = 3.0;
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

  void _onStyle() {
    if (!mounted) return;
    if (!_ticker.isActive) {
      _step(0.016, snap: true);
      _repaint.value++;
    }
  }

  void _onBus() {
    final b = CharacterBus.i;
    _speaking = b.speaking;
    _listening = b.listening;
    _thinking = b.thinking;
    _lastActivity = DateTime.now();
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
    _lastActivity = DateTime.now();
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return;
    final c = box.localToGlobal(box.size.center(Offset.zero));
    final d = e.position - c;
    final reach = math.max(220.0, box.size.width * 3);
    _tx = (d.dx / reach).clamp(-1.0, 1.0).toDouble();
    _ty = (d.dy / reach).clamp(-1.0, 1.0).toDouble();
    _lastPointer = DateTime.now();
  }

  bool _onKey(KeyEvent e) {
    if (e is! KeyDownEvent || !mounted) return false;
    _lastActivity = DateTime.now();
    _tx = 0;
    _ty = 0.45;
    _lastPointer = DateTime.now();
    return false;
  }

  void _onTick(Duration el) {
    final dt0 = (el - _lastEl).inMicroseconds / 1000000.0;
    if (MotionPrefs.i.pressured && dt0 < 0.06) return;
    _lastEl = el;
    _step(dt0.clamp(0.0, 0.1).toDouble());
    _repaint.value++;
  }

  static double _vis(String c) {
    if ('aou'.contains(c)) return 0.85;
    if ('ei'.contains(c)) return 0.5;
    if (c == ' ' || '.,!?;:'.contains(c)) return 0.06;
    return 0.28;
  }

  void _step(double dt, {bool snap = false}) {
    final f = _f;
    final bus = CharacterBus.i;
    dt = snap ? dt : dt * CharStyle.i.speed;
    f.t += dt;
    final t = f.t;
    final now = DateTime.now();
    final k = snap ? 1.0 : 1 - math.exp(-dt * 8);
    final kEye = snap ? 1.0 : 1 - math.exp(-dt * 11);
    final kHead = snap ? 1.0 : 1 - math.exp(-dt * 3.5);
    final kMouth = snap ? 1.0 : 1 - math.exp(-dt * 30);

    // Falls asleep when nothing has happened for a while, wakes up surprised.
    final asleepNow = !_reduced && now.difference(_lastActivity).inSeconds > 45 && !_speaking && !_listening && !_thinking;
    if (_wasAsleep && !asleepNow) {
      _mood = CharMood.surprised;
      _moodUntil = t + 1.4;
    }
    _wasAsleep = asleepNow;

    final live = !_reduced && CharStyle.i.eyeTracking && now.difference(_lastPointer).inMilliseconds < 2500 && now.difference(bus.lookAt).inMilliseconds > 2000;

    // Which state is active: voice states first, then timed reactions, then sleep, then idle.
    final CharMood m = _reduced
        ? (_speaking ? CharMood.speaking : CharMood.idle)
        : _speaking
            ? CharMood.speaking
            : _listening
                ? CharMood.listening
                : _thinking
                    ? CharMood.thinking
                    : (t < _moodUntil ? _mood : (asleepNow ? CharMood.sleeping : CharMood.idle));

    double smile = 0.5, squint = 0, eyeOpen = 1, brL = 0, brR = 0, brTilt = 0, open = 0, amp = 0;
    double armR = 0, armL = 0, headTilt = 0, lean = 0, swayAmp = 0, sparkle = 0, zz = 0, dots = 0, listen = 0, stepAmp = 0;
    double nodAmp = 0, gest = 0, smirk = 0;
    bool wave = false, dance = false;
    double? lookX, lookY;
    switch (m) {
      case CharMood.idle:
        break;
      case CharMood.welcome:
        smile = 1;
        squint = 0.6;
        armR = 1;
        wave = true;
        amp = 2;
        break;
      case CharMood.waving:
        smile = 0.9;
        squint = 0.3;
        armR = 1;
        wave = true;
        break;
      case CharMood.happy:
        nodAmp = 0.8;
        smile = 1;
        squint = 0.85;
        open = 0.15;
        amp = 3;
        break;
      case CharMood.excited:
        smile = 1;
        squint = 0.4;
        open = 0.55;
        amp = 8;
        armR = 1;
        armL = 1;
        break;
      case CharMood.celebrating:
        smile = 1;
        squint = 0.5;
        open = 0.5;
        amp = 6;
        armR = 1;
        armL = 1;
        sparkle = 1;
        break;
      case CharMood.dancing:
        smile = 1;
        squint = 0.6;
        open = 0.2;
        amp = 2;
        swayAmp = 5;
        dance = true;
        sparkle = 0.6;
        break;
      case CharMood.walking:
        smile = 0.7;
        stepAmp = 1;
        break;
      case CharMood.sad:
        smile = -1;
        eyeOpen = 0.75;
        brTilt = 1;
        lean = 0.2;
        headTilt = 0.1;
        break;
      case CharMood.concerned:
        smile = -0.55;
        brTilt = 1;
        break;
      case CharMood.curious:
        smile = 0.15;
        brR = 1;
        open = 0.25;
        headTilt = 0.12;
        break;
      case CharMood.surprised:
        smile = 0;
        eyeOpen = 1.3;
        open = 0.6;
        brL = 1;
        brR = 1;
        amp = 4;
        lean = -0.1;
        break;
      case CharMood.thinking:
        smile = 0;
        brR = 0.8;
        lookX = 0.55;
        lookY = -0.6;
        headTilt = 0.08;
        dots = 1;
        break;
      case CharMood.listening:
        nodAmp = 0.35;
        smile = 0.4;
        eyeOpen = 1.15;
        brL = 0.4;
        brR = 0.4;
        headTilt = 0.1;
        listen = 1;
        break;
      case CharMood.speaking:
        gest = 1;
        nodAmp = 0.35;
        lookX = 0;
        lookY = 0;
        smile = 0.6;
        break;
      case CharMood.confused:
        smile = -0.15;
        smirk = 1;
        brL = 1;
        brTilt = 0.5;
        open = 0.12;
        headTilt = 0.16;
        lookX = 0.45;
        lookY = -0.25;
        break;
      case CharMood.encouraging:
        smile = 0.9;
        squint = 0.25;
        eyeOpen = 1.08;
        brL = 0.3;
        brR = 0.3;
        headTilt = -0.05;
        nodAmp = 1;
        armR = 0.12;
        gest = 0.6;
        break;
      case CharMood.sleeping:
        smile = 0.2;
        eyeOpen = 0;
        lean = 0.22;
        headTilt = 0.12;
        zz = 1;
        break;
    }

    final ex = CharStyle.i.expr;
    amp *= ex;
    swayAmp *= ex;
    nodAmp *= ex;
    gest *= ex;
    headTilt *= ex;

    // Occasional small head tilt while idle.
    if (m == CharMood.idle && !_reduced) {
      if (t >= _nextTilt) {
        _tiltUntil = t + 1.6;
        _tiltDir = _rnd.nextBool() ? 1.0 : -1.0;
        _nextTilt = t + (7 + _rnd.nextDouble() * 8) * CharStyle.i.idleGap;
      }
      if (t < _tiltUntil) headTilt = 0.1 * _tiltDir;
    }
    if (dance) {
      final w = math.sin(t * 6);
      armR = 0.55 + 0.45 * w;
      armL = 0.55 - 0.45 * w;
      headTilt = w * 0.14;
    }

    // Eyes and head.
    if (t >= _nextGlance) {
      _glx = (_rnd.nextDouble() - 0.5) * 0.8;
      _gly = (_rnd.nextDouble() - 0.5) * 0.4;
      _jl = (_rnd.nextDouble() - 0.5) * 0.3;
      _jr = (_rnd.nextDouble() - 0.5) * 0.3;
      _nextGlance = t + (1.5 + _rnd.nextDouble() * 3) * CharStyle.i.idleGap;
    }
    double tx, ty;
    if (bus.dragX != null) {
      tx = bus.dragX!;
      ty = bus.dragY ?? 0;
    } else if (_reduced || m == CharMood.sleeping || m == CharMood.listening) {
      tx = 0;
      ty = 0;
    } else if (lookX != null) {
      tx = lookX;
      ty = lookY ?? 0;
    } else if (live) {
      tx = _tx;
      ty = _ty;
    } else {
      tx = _glx;
      ty = _gly;
    }
    if (t >= _nextMicro) {
      _msx = (_rnd.nextDouble() - 0.5) * 0.14;
      _nextMicro = t + 0.3 + _rnd.nextDouble() * 0.8;
    }
    final jl = _reduced ? 0.0 : _jl + _msx, jr = _reduced ? 0.0 : _jr + _msx;
    f.gxL += (tx + jl - f.gxL) * kEye;
    f.gyL += (ty - f.gyL) * kEye;
    f.gxR += (tx + jr - f.gxR) * kEye;
    f.gyR += (ty - f.gyR) * kEye;
    f.gx = (f.gxL + f.gxR) / 2;
    f.gy = (f.gyL + f.gyR) / 2;
    final hxT = bus.dragX ?? ((live && lookX == null && m != CharMood.sleeping) ? _tx : (lookX ?? 0) * 0.5);
    final hyT = (live && lookX == null && m != CharMood.sleeping) ? _ty : (lookY ?? 0) * 0.5;
    f.hx += (hxT - f.hx) * kHead;
    f.hy += (hyT - f.hy) * kHead;

    // Random blinking.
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

    // Smooth every expression value.
    f.smile += (smile - f.smile) * k;
    f.squint += (squint - f.squint) * k;
    f.eyeOpen += (eyeOpen - f.eyeOpen) * k;
    f.brL += (brL - f.brL) * k;
    f.brR += (brR - f.brR) * k;
    f.brTilt += (brTilt - f.brTilt) * k;
    f.armR += (armR - f.armR) * k;
    f.armL += (armL - f.armL) * k;
    f.headTilt += (headTilt - f.headTilt) * k;
    f.lean += (lean - f.lean) * k;
    f.sparkle += (sparkle - f.sparkle) * k;
    f.zz += (zz - f.zz) * k;
    f.dots += (dots - f.dots) * k;
    f.listen += (listen - f.listen) * k;
    f.stepAmp += (stepAmp - f.stepAmp) * k;
    f.bounceAmp += (amp - f.bounceAmp) * k;
    f.swayAmp += (swayAmp - f.swayAmp) * k;

    // Motion that depends on time.
    if (f.stepAmp > 0.02) f.phase += dt * 8;
    f.bounce = _reduced ? 0 : -f.bounceAmp * math.sin(t * 9).abs();
    f.sway = _reduced ? 0 : math.sin(t * 6) * f.swayAmp;
    f.bob = (_reduced || f.stepAmp < 0.05) ? 0 : -f.stepAmp * 2.2 * math.sin(f.phase).abs();
    f.swing = _reduced ? 0 : math.sin(f.phase) * 0.35 * f.stepAmp;
    f.wave = (_reduced || !wave) ? 0 : math.sin(t * 14) * 0.35 * f.armR;
    f.breath = _reduced ? 0 : math.sin(t * (m == CharMood.sleeping ? 1.0 : 1.8));
    f.antenna = _reduced ? 0 : math.sin(t * 2.6) * (m == CharMood.idle ? 0.6 : 1.4);
    f.mic = bus.micLevel > 0.02 ? bus.micLevel : 0.35 + 0.25 * math.sin(t * 5);
    f.nodAmp += (nodAmp - f.nodAmp) * k;
    f.gestAmp += (gest - f.gestAmp) * k;
    f.smirk += (smirk - f.smirk) * k;
    f.act += (((m == CharMood.speaking || m == CharMood.listening || m == CharMood.thinking) ? 1.0 : 0.0) - f.act) * k;
    f.nod = _reduced ? 0.0 : math.sin(t * 4.5) * f.nodAmp * 0.12;
    f.gesture = _reduced ? 0.0 : (math.sin(t * 3.1) + 0.5 * math.sin(t * 5.3)) * 0.2 * f.gestAmp;
    f.shift = _reduced ? 0.0 : math.sin(t * 0.45) * 0.9 * (m == CharMood.sleeping ? 0.0 : 1.0);
    f.shoulder = _reduced ? 0.0 : f.breath * 0.5 - f.bounceAmp * 0.12 + f.lean * 4;

    // Mouth: follows the spoken text while speaking, closes the instant speech stops.
    if (m == CharMood.speaking) {
      if (!_wasSpeaking) _speakStart = t;
      double v;
      if (_reduced) {
        v = 0.3;
      } else {
        final s = bus.speechText;
        if (s.isNotEmpty) {
          v = _vis(s[((t - _speakStart) * 14).floor() % s.length].toLowerCase());
        } else {
          v = 0.12 + 0.7 * (math.sin(t * 13) * math.sin(t * 5.3)).abs();
        }
      }
      f.mouth += (v - f.mouth) * kMouth;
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
    CharStyle.i.removeListener(_onStyle);
    if (_routed) GestureBinding.instance.pointerRouter.removeGlobalRoute(_onPointer);
    HardwareKeyboard.instance.removeHandler(_onKey);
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

  /// If the head turns AWAY from the cursor, change this to 1.0
  static const double _turn = -1.0;

  static Color get _white => CharStyle.i.light;
  static Color get _cream => CharStyle.i.cream;
  static Color get _shade => CharStyle.i.shade;

  void _hat(Canvas c, int k, Color accent) {
    final dark = Color.lerp(accent, Colors.black, 0.28)!;
    final fillA = Paint()..color = accent;
    final fillD = Paint()..color = dark;
    switch (k) {
      case 1:
        {
          c.drawPath(Path()..moveTo(23, 19)..quadraticBezierTo(23, 1.5, 50, 1.5)..quadraticBezierTo(77, 1.5, 77, 19)..close(), fillA);
          c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTRB(22, 16, 78, 19.5), const Radius.circular(1.8)), fillD);
          c.drawOval(const Rect.fromLTRB(29, 17.5, 71, 24.5), fillD);
          c.drawCircle(const Offset(50, 2.2), 1.8, fillD);
        }
        break;
      case 2:
        {
          c.drawPath(Path()..moveTo(24, 19)..quadraticBezierTo(24, 2.5, 50, 2.5)..quadraticBezierTo(76, 2.5, 76, 19)..close(), fillA);
          c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTRB(22, 14, 78, 21), const Radius.circular(3)), fillD);
          for (var i = 0; i < 7; i++) {
            final x = 27.0 + i * 7.67;
            c.drawLine(Offset(x, 14.6), Offset(x, 20.4), Paint()..color = accent.withValues(alpha: 0.55)..strokeWidth = 1.1);
          }
          c.drawCircle(const Offset(50, 2.5), 4.2, Paint()..color = Colors.white);
        }
        break;
      case 3:
        {
          c.drawPath(Path()..moveTo(32, 18)..lineTo(68, 18)..lineTo(50, 1)..close(), fillA);
          c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTRB(31, 15.5, 69, 19), const Radius.circular(1.5)), fillD);
          const dots = [Offset(45, 12), Offset(54, 9), Offset(50, 14), Offset(58, 13)];
          for (final d in dots) {
            c.drawCircle(d, 1.2, Paint()..color = const Color(0xFFFFE08A));
          }
          c.drawCircle(const Offset(50, 1.8), 2.8, Paint()..color = const Color(0xFFFFE08A));
        }
        break;
      case 4:
        {
          c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTRB(34, 10, 66, 20), const Radius.circular(3)), Paint()..color = const Color(0xFF22232A));
          final board = Path()..moveTo(50, 3.5)..lineTo(84, 11)..lineTo(50, 18.5)..lineTo(16, 11)..close();
          c.drawPath(board, Paint()..color = const Color(0xFF2A2B33));
          c.drawPath(board, Paint()..color = Colors.white.withValues(alpha: 0.18)..style = PaintingStyle.stroke..strokeWidth = 0.7);
          final cord = Paint()..color = accent..style = PaintingStyle.stroke..strokeWidth = 1.2..strokeCap = StrokeCap.round;
          c.drawPath(Path()..moveTo(50, 11)..lineTo(78, 12.5)..lineTo(78, 21), cord);
          c.drawCircle(const Offset(78, 22.5), 2, Paint()..color = accent);
        }
        break;
      case 5:
        {
          c.drawPath(Path()..moveTo(23, 18)..quadraticBezierTo(24, 3, 50, 3)..quadraticBezierTo(70, 3, 79, 15)..lineTo(79, 18)..close(), Paint()..color = const Color(0xFFD62828));
          c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTRB(21, 14.5, 79, 21), const Radius.circular(3.2)), Paint()..color = const Color(0xFFF8F8F8));
          c.drawCircle(const Offset(79, 13.5), 4.2, Paint()..color = const Color(0xFFF8F8F8));
        }
        break;
    }
  }

  void _glasses(Canvas c, int kind, double fx, double fy, Color accent) {
    final centers = [Offset(fx - 10.5, fy - 2), Offset(fx + 10.5, fy - 2)];
    final rim = kind == 3 ? const Color(0xFF111111) : Color.lerp(accent, Colors.black, 0.35)!;
    final stroke = Paint()
      ..color = rim
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round;
    final lens = Paint()..color = kind == 3 ? const Color(0xC7101010) : Colors.white.withValues(alpha: 0.1);
    final glint = Paint()
      ..color = Colors.white.withValues(alpha: kind == 3 ? 0.5 : 0.35)
      ..strokeWidth = 1
      ..strokeCap = StrokeCap.round;
    for (final ce in centers) {
      if (kind == 1) {
        c.drawCircle(ce, 8.2, lens);
        c.drawCircle(ce, 8.2, stroke);
      } else {
        final rr = RRect.fromRectAndRadius(
          Rect.fromCenter(center: ce, width: kind == 3 ? 17.5 : 16, height: kind == 3 ? 12 : 14),
          Radius.circular(kind == 3 ? 4.5 : 3.5),
        );
        c.drawRRect(rr, lens);
        c.drawRRect(rr, stroke);
      }
      c.drawLine(ce + const Offset(-3.5, -3), ce + const Offset(-1.5, -4.6), glint);
    }
    c.drawLine(Offset(fx - 2.3, fy - 3), Offset(fx + 2.3, fy - 3), stroke);
  }

  void _outfit(Canvas c, int k, Color accent, RRect body) {
    c.save();
    c.clipRRect(body);
    switch (k) {
      case 1:
        {
          final navy = Paint()..color = const Color(0xFF2D3748);
          c.drawPath(Path()..moveTo(31, 64)..lineTo(46, 64)..lineTo(50, 82)..lineTo(41, 90)..lineTo(31, 90)..close(), navy);
          c.drawPath(Path()..moveTo(69, 64)..lineTo(54, 64)..lineTo(50, 82)..lineTo(59, 90)..lineTo(69, 90)..close(), navy);
          final ln = Paint()..color = Colors.white.withValues(alpha: 0.25)..style = PaintingStyle.stroke..strokeWidth = 0.8;
          c.drawLine(const Offset(46, 64), const Offset(50, 82), ln);
          c.drawLine(const Offset(54, 64), const Offset(50, 82), ln);
          c.drawRect(const Rect.fromLTWH(34, 74, 4, 1.6), Paint()..color = accent);
        }
        break;
      case 2:
        {
          final slate = Paint()..color = const Color(0xFF4B5563);
          final deep = Paint()..color = const Color(0xFF3B4350);
          c.drawRect(const Rect.fromLTRB(31, 64, 69, 90), slate);
          c.drawOval(const Rect.fromLTRB(38, 60.5, 62, 69), deep);
          final str = Paint()..color = Colors.white..strokeWidth = 1.1..strokeCap = StrokeCap.round;
          c.drawLine(const Offset(46, 66), const Offset(45, 75), str);
          c.drawLine(const Offset(54, 66), const Offset(55, 75), str);
          c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTRB(38, 80, 62, 88), const Radius.circular(3)), deep);
        }
        break;
      case 3:
        {
          final strap = Paint()..color = const Color(0xFF3B6EA8)..style = PaintingStyle.stroke..strokeWidth = 4.2;
          c.drawLine(const Offset(36, 63), const Offset(38.5, 90), strap);
          c.drawLine(const Offset(64, 63), const Offset(61.5, 90), strap);
          c.drawLine(const Offset(37, 78), const Offset(63, 78), Paint()..color = const Color(0xFF2E5784)..strokeWidth = 1.6);
        }
        break;
      case 4:
        {
          final ln = Paint()..color = accent..style = PaintingStyle.stroke..strokeWidth = 1.1..strokeJoin = StrokeJoin.round;
          c.drawPath(Path()..moveTo(33, 88)..lineTo(33, 77)..lineTo(38, 72)..lineTo(38, 66), ln);
          c.drawPath(Path()..moveTo(67, 88)..lineTo(67, 77)..lineTo(62, 72)..lineTo(62, 66), ln);
          c.drawCircle(const Offset(38, 66), 1.3, Paint()..color = accent);
          c.drawCircle(const Offset(62, 66), 1.3, Paint()..color = accent);
          c.drawRect(const Rect.fromLTRB(31, 85, 69, 87), Paint()..color = accent.withValues(alpha: 0.55));
        }
        break;
      case 5:
        {
          c.drawPath(Path()..moveTo(31, 67)..lineTo(38, 64)..lineTo(69, 84)..lineTo(69, 90)..lineTo(63, 90)..lineTo(31, 71)..close(), Paint()..color = const Color(0xFFF4B400));
          const dots = [Offset(36, 82), Offset(42, 87), Offset(58, 68), Offset(64, 75), Offset(34, 76)];
          const cols = [Color(0xFFE63946), Color(0xFF2F80ED), Color(0xFF14A38B), Color(0xFFE5518D), Color(0xFFF4B400)];
          for (var i = 0; i < dots.length; i++) {
            c.drawCircle(dots[i], 1.5, Paint()..color = cols[i]);
          }
        }
        break;
      case 6:
        {
          final red = Paint()..color = const Color(0xFFC0392B);
          final wh = Paint()..color = Colors.white.withValues(alpha: 0.9);
          c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTRB(33, 62, 67, 69.5), const Radius.circular(3.5)), red);
          c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTRB(57, 66, 64.5, 84), const Radius.circular(2)), red);
          for (final x in [38.0, 45.0, 55.0]) {
            c.drawRect(Rect.fromLTWH(x, 62.5, 2, 6.5), wh);
          }
          c.drawRect(const Rect.fromLTWH(57, 74, 7.5, 2), wh);
          c.drawRect(const Rect.fromLTWH(57, 79, 7.5, 2), wh);
        }
        break;
      case 7:
        {
          const cols = [Color(0xFFFF6FA5), Color(0xFFFFC53D), Color(0xFFFF8A3D)];
          for (var i = 0; i < 9; i++) {
            final a = math.pi * (0.08 + 0.84 * i / 8);
            final p = Offset(50 + math.cos(a) * 15.5, 64.5 + math.sin(a) * 10);
            c.drawCircle(p, 2.3, Paint()..color = cols[i % 3]);
            c.drawCircle(p, 0.8, Paint()..color = Colors.white.withValues(alpha: 0.8));
          }
        }
        break;
    }
    c.restore();
  }

  void _layer(Canvas c, bool lite, double cx, double cy, double z, double ry, double rx, void Function() draw) {
    c.save();
    if (lite) {
      c.translate(z * math.sin(ry), -z * math.sin(rx));
    } else {
      final m = Matrix4.identity()
        ..setEntry(3, 2, 0.004)
        ..translate(cx, cy)
        ..rotateY(ry)
        ..rotateX(rx)
        ..translate(0.0, 0.0, z)
        ..translate(-cx, -cy);
      c.transform(m.storage);
    }
    draw();
    c.restore();
  }

  @override
  void paint(Canvas c, Size size) {
    final lite = MotionPrefs.i.pressured;
    final orange = CharStyle.i.accent;
    final ry = _turn * f.hx * (CharacterBus.i.dragX != null ? 0.84 : 0.42);
    final rx = -_turn * (f.hy * 0.3 + f.lean) + f.nod;
    final lift = f.bounce + f.bob;

    c.save();
    c.scale(size.width / 100);

    if (!lite) {
      final r = Rect.fromCircle(center: const Offset(50, 50), radius: 50);
      c.drawCircle(const Offset(50, 50), 50, Paint()..shader = RadialGradient(colors: [orange.withValues(alpha: 0.16 + 0.2 * f.act), orange.withValues(alpha: 0)]).createShader(r));
    }

    // ground shadow shrinks when the character jumps
    final sh = (1 + lift / 14).clamp(0.55, 1.0).toDouble();
    c.drawOval(Rect.fromCenter(center: Offset(50 + f.sway, 97), width: 50 * sh, height: 7 * sh), Paint()..color = Colors.black.withValues(alpha: 0.2 * sh));

    if (f.sparkle > 0.05 && !lite) {
      for (var i = 0; i < 7; i++) {
        final a = f.t * 1.5 + i * 0.9;
        final r = 34.0 + (i % 3) * 5;
        final p = Offset(50 + math.cos(a) * r, 40 + math.sin(a * 1.3) * r * 0.7);
        final tw = math.sin(f.t * 6 + i).abs();
        c.drawCircle(p, 1.2 + 1.4 * tw, Paint()..color = (i.isEven ? orange : DT.amber).withValues(alpha: f.sparkle * (0.4 + 0.6 * tw)));
      }
    }

    c.save();
    c.translate(f.sway + f.shift, lift);

    // feet
    final lf = math.max(0.0, math.sin(f.phase)) * -3 * f.stepAmp;
    final rf = math.max(0.0, -math.sin(f.phase)) * -3 * f.stepAmp;
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(41, 92.5 + lf), width: 12, height: 6), const Radius.circular(3)), Paint()..color = orange);
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(59, 92.5 + rf), width: 12, height: 6), const Radius.circular(3)), Paint()..color = orange);

    // body
    _layer(c, lite, 50, 78, 0, ry * 0.35, 0, () {
      final body = RRect.fromRectAndRadius(const Rect.fromLTRB(31, 64, 69, 90), const Radius.circular(14));
      c.save();
      c.translate(50, 90);
      c.scale(1 + 0.015 * f.breath);
      c.translate(-50, -90);
      c.drawRRect(body, Paint()..shader = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [_white, _cream, _shade]).createShader(body.outerRect));
      c.save();
      c.clipRRect(body);
      c.drawRect(const Rect.fromLTRB(31, 80, 69, 82.5), Paint()..color = orange.withValues(alpha: 0.9));
      c.restore();
      if (CharStyle.i.outfit != 0) _outfit(c, CharStyle.i.outfit, orange, body);
      final pulse = 0.12 + 0.1 * (f.breath + 1) / 2;
      c.drawCircle(const Offset(50, 72.5), 7, Paint()..color = orange.withValues(alpha: pulse));
      final hg = Path()
        ..moveTo(47, 68.5)
        ..lineTo(53, 68.5)
        ..lineTo(50, 72.5)
        ..close()
        ..moveTo(50, 72.5)
        ..lineTo(53, 76.5)
        ..lineTo(47, 76.5)
        ..close();
      c.drawPath(hg, Paint()..color = orange);
      c.restore();
    });

    // arms
    void arm(Offset sh0, double side, double raise, double extra) {
      final a = 0.3 + raise * 2.4 + extra;
      final hand = sh0 + Offset(side * math.sin(a) * 17, math.cos(a) * 17);
      c.drawLine(sh0, hand, Paint()..color = _cream..strokeWidth = 5.5..strokeCap = StrokeCap.round);
      c.drawCircle(hand, 4, Paint()..color = orange);
    }

    arm(Offset(68, 72 + f.shoulder), 1, f.armR, f.wave + f.swing + f.gesture);
    arm(Offset(32, 72 + f.shoulder), -1, f.armL, -f.swing + f.gesture * 0.6);

    // head
    c.save();
    c.translate(50, 38);
    c.rotate(f.headTilt);
    c.translate(-50, -38);

    final ax = 50 + f.hx * 2 + f.antenna;
    c.drawLine(const Offset(50, 13), Offset(ax, 4.5), Paint()..color = _shade..strokeWidth = 1.6..strokeCap = StrokeCap.round);
    if (!lite) c.drawCircle(Offset(ax, 3.8), 5, Paint()..color = orange.withValues(alpha: 0.25));
    c.drawCircle(Offset(ax, 3.8), 3.2, Paint()..color = orange);

    _layer(c, lite, 50, 38, 0, ry, rx, () {
      for (final x in [20.5, 79.5]) {
        c.drawCircle(Offset(x, 38), 5, Paint()..color = orange);
        c.drawCircle(Offset(x, 38), 2.4, Paint()..color = _white);
      }
      final headRect = Rect.fromCenter(center: const Offset(50, 38), width: 60, height: 52);
      final head = RRect.fromRectAndRadius(headRect, Radius.circular(CharStyle.i.headRadius));
      c.drawRRect(head, Paint()..shader = RadialGradient(center: const Alignment(-0.5, -0.7), radius: 1.2, colors: [_white, _cream, _shade], stops: [0.0, 0.6, 1.0]).createShader(headRect));
      c.drawRRect(head, Paint()..color = _shade..style = PaintingStyle.stroke..strokeWidth = 0.8);
      c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTRB(43, 14.5, 57, 17.5), const Radius.circular(1.5)), Paint()..color = orange);
      if (!lite) {
        c.save();
        c.translate(36, 22);
        c.rotate(-0.5);
        c.drawOval(Rect.fromCenter(center: Offset.zero, width: 16, height: 5), Paint()..color = Colors.white.withValues(alpha: 0.7));
        c.restore();
      }
    });

    if (CharStyle.i.hat != 0) _layer(c, lite, 50, 38, 2, ry, rx, () => _hat(c, CharStyle.i.hat, orange));
    _layer(c, lite, 50, 38, -8, ry, rx, () {
      final pr = RRect.fromRectAndRadius(Rect.fromCenter(center: const Offset(50, 39.5), width: 48, height: 36), const Radius.circular(15));
      c.drawRRect(pr, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF211A15), Color(0xFF0B0908)]).createShader(pr.outerRect));
      c.drawRRect(pr, Paint()..color = _shade.withValues(alpha: 0.6)..style = PaintingStyle.stroke..strokeWidth = 0.7);
      if (!lite) {
        c.save();
        c.clipRRect(pr);
        c.drawPath(
          Path()
            ..moveTo(30, 22)
            ..lineTo(44, 22)
            ..lineTo(34, 56)
            ..lineTo(26, 56)
            ..close(),
          Paint()..color = Colors.white.withValues(alpha: 0.06),
        );
        c.restore();
      }
    });

    _layer(c, lite, 50, 38, -11, ry, rx, () {
      final fx = 50 + f.gx * 1.2;
      final fy = 39.5 + f.gy * 0.8;

      void eye(Offset ce, double gx, double gy) {
        final open = (f.eyeOpen * (1 - f.blink)).clamp(0.0, 1.4).toDouble();
        final happy = f.squint > 0.45;
        if (happy || open < 0.12) {
          final p = Path();
          if (happy) {
            p
              ..moveTo(ce.dx - 4.8, ce.dy + 2)
              ..quadraticBezierTo(ce.dx, ce.dy - 5, ce.dx + 4.8, ce.dy + 2);
          } else {
            p
              ..moveTo(ce.dx - 4.8, ce.dy + 1)
              ..quadraticBezierTo(ce.dx, ce.dy + 3.6, ce.dx + 4.8, ce.dy + 1);
          }
          c.drawPath(p, Paint()..color = orange..style = PaintingStyle.stroke..strokeWidth = 2.4..strokeCap = StrokeCap.round);
          return;
        }
        final h = 13.0 * CharStyle.i.eyeH * open * (1 - f.squint * 0.9);
        final oval = Rect.fromCenter(center: ce, width: 11.5 * CharStyle.i.eyeW, height: math.max(h, 1.5));
        if (!lite) c.drawOval(oval.inflate(1.4), Paint()..color = orange.withValues(alpha: 0.18));
        c.drawOval(oval, Paint()..color = _white);
        if (h > 3) {
          c.save();
          c.clipPath(Path()..addOval(oval));
          final ic = ce + Offset(gx * 1.6, gy * 2.4);
          c.drawCircle(ic, 4.2, Paint()..shader = RadialGradient(colors: [CharStyle.i.irisLight, CharStyle.i.iris]).createShader(Rect.fromCircle(center: ic, radius: 4.2)));
          c.drawCircle(ic, 2.0, Paint()..color = const Color(0xFF1C1612));
          c.drawCircle(ic + const Offset(-1.2, -1.4), 1.0, Paint()..color = Colors.white);
          if (CharStyle.i.eyeStyle == 3) c.drawCircle(ic + const Offset(1.4, 1.3), 0.65, Paint()..color = Colors.white);
          c.restore();
        }
      }

      eye(Offset(fx - 10.5, fy - 2), f.gxL, f.gyL);
      eye(Offset(fx + 10.5, fy - 2), f.gxR, f.gyR);

      final bp = Paint()..color = orange.withValues(alpha: 0.8)..strokeWidth = 1.5..strokeCap = StrokeCap.round;
      final by = fy - 10.5;
      final upL = f.brL * 3.5, upR = f.brR * 3.5;
      c.drawLine(Offset(fx - 15, by - upL + 1.0 * f.brTilt), Offset(fx - 5, by - upL - 3.0 * f.brTilt), bp);
      c.drawLine(Offset(fx + 5, by - upR - 3.0 * f.brTilt), Offset(fx + 15, by - upR + 1.0 * f.brTilt), bp);

      final sm = f.smile.clamp(-1.0, 1.0).toDouble();
      final cheek = Paint()..color = orange.withValues(alpha: 0.28 * sm.clamp(0.0, 1.0).toDouble());
      c.drawCircle(Offset(fx - 18, fy + 6), 3.4, cheek);
      c.drawCircle(Offset(fx + 18, fy + 6), 3.4, cheek);

      if (CharStyle.i.glasses != 0) _glasses(c, CharStyle.i.glasses, fx, fy, orange);
      final my = fy + 11;
      if (f.mouth > 0.08) {
        final mo = Rect.fromCenter(center: Offset(fx, my + f.mouth * 2), width: 9 + 2 * f.mouth, height: 2 + 8 * f.mouth);
        c.drawOval(mo, Paint()..color = const Color(0xFF3A1208));
        c.drawOval(mo, Paint()..color = orange..style = PaintingStyle.stroke..strokeWidth = 1.2);
      } else {
        final p = Path()
          ..moveTo(fx - 6, my + f.smirk * 1.4)
          ..quadraticBezierTo(fx, my + 7 * sm, fx + 6, my - f.smirk * 1.4);
        c.drawPath(p, Paint()..color = orange..style = PaintingStyle.stroke..strokeWidth = 2.2..strokeCap = StrokeCap.round);
      }
    });

    c.restore();

    if (f.listen > 0.05) {
      final lvl = f.mic.clamp(0.0, 1.0).toDouble();
      for (var k = 0; k < 2; k++) {
        final r = 9.0 + k * 5 + lvl * 5;
        final a = f.listen * (0.55 - k * 0.2) * (0.5 + lvl * 0.5);
        final pt = Paint()..color = orange.withValues(alpha: a)..style = PaintingStyle.stroke..strokeWidth = 1.6..strokeCap = StrokeCap.round;
        c.drawArc(Rect.fromCircle(center: const Offset(20.5, 38), radius: r), math.pi - 0.9, 1.8, false, pt);
        c.drawArc(Rect.fromCircle(center: const Offset(79.5, 38), radius: r), -0.9, 1.8, false, pt);
      }
    }

    if (f.dots > 0.05) {
      for (var i = 0; i < 3; i++) {
        final a = f.dots * (0.3 + 0.7 * math.max(0.0, math.sin(f.t * 5 - i * 0.9)));
        c.drawCircle(Offset(74.0 + i * 6, 14.0 - i * 4), 1.6 + i * 0.6, Paint()..color = orange.withValues(alpha: a));
      }
    }

    if (f.zz > 0.05) {
      for (var k = 0; k < 2; k++) {
        final ph = (f.t * 0.5 + k * 0.5) % 1.0;
        final o = Offset(70 + ph * 10, 22 - ph * 14);
        final sz = 3.0 + k * 2;
        final a = f.zz * math.sin(math.pi * ph);
        final z = Path()
          ..moveTo(o.dx, o.dy)
          ..lineTo(o.dx + sz, o.dy)
          ..lineTo(o.dx, o.dy + sz)
          ..lineTo(o.dx + sz, o.dy + sz);
        c.drawPath(z, Paint()..color = orange.withValues(alpha: a)..style = PaintingStyle.stroke..strokeWidth = 1.2..strokeJoin = StrokeJoin.round);
      }
    }

    c.restore();
    c.restore();
  }

  @override
  bool shouldRepaint(covariant _CharPainter old) => false;
}

/// Assistant card at the top of Today. Tap: opens the assistant. Long-press: cycles through every state.
class AssistantCard extends StatefulWidget {
  const AssistantCard({super.key});
  @override
  State<AssistantCard> createState() => _AssistantCardState();
}

class _AssistantCardState extends State<AssistantCard> {
  static bool _overdueNoted = false;
  int _demo = 0;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _checkOverdue(AppState s) {
    if (_overdueNoted || _timer != null) return;
    if (!s.tasks.any((t) => !t.done && t.overdue)) return;
    _overdueNoted = true;
    _timer = Timer(const Duration(milliseconds: 3200), () {
      if (mounted) CharacterBus.i.react(CharMood.concerned);
    });
  }

  void _cycle() {
    final all = CharMood.values.where((m) => m != CharMood.idle).toList();
    final m = all[_demo % all.length];
    _demo++;
    CharacterBus.i.react(m, force: true);
    final sm = ScaffoldMessenger.of(context);
    sm.clearSnackBars();
    sm.showSnackBar(SnackBar(content: Text('State: ${m.name}'), duration: const Duration(milliseconds: 900)));
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    _checkOverdue(s);
    return ListenableBuilder(
      listenable: MotionPrefs.i,
      builder: (context, _) {
        if (!MotionPrefs.i.character) return const SizedBox.shrink();
        final p = Palette.of(context);
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: GestureDetector(
            onLongPress: _cycle,
            child: DTCard(
              onTap: () {
                CharacterBus.i.lookAtUser();
                CharacterBus.i.react(CharMood.happy);
                _openPanel(context);
              },
              padding: const EdgeInsets.fromLTRB(12, 8, 16, 8),
              child: Row(children: [
                const CharStage(size: 80, greet: true),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text('DAYTIM Assistant', style: serif(context, size: 18)),
                    const SizedBox(height: 2),
                    Text('Tap me to chat about your day', style: TextStyle(color: p.muted, fontSize: 13)),
                  ]),
                ),
                IconButton(tooltip: 'Customize character', visualDensity: VisualDensity.compact, icon: Icon(Icons.palette_outlined, color: p.muted), onPressed: () => openCharacterStudio(context)),
              Icon(Icons.chevron_right, color: p.muted),
              ]),
            ),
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
  final TextEditingController _ctrl = TextEditingController();
  bool _busy = false, _voice = false, _thinking = false;
  String _reply = '';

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

  String _answer(String q) {
    final r = _answerBase(q);
    if (r.startsWith('I can tell you') || r.startsWith('Hello')) return r;
    return CharStyle.i.phrase(r);
  }

  String _answerBase(String q) {
    final s = widget.state;
    final x = q.toLowerCase();
    final open = s.tasks.where((t) => !t.done).toList();
    String names(Iterable<TaskItem> l) => l.take(3).map((t) => t.title).join(', ');
    if (x.contains('overdue') || x.contains('late')) {
      final o = open.where((t) => t.overdue).toList();
      return o.isEmpty ? 'Nothing is overdue. Nice work!' : 'You have ${o.length} overdue: ${names(o)}.';
    }
    if (x.contains('habit')) {
      final h = s.habitsToGo;
      return h == 0 ? 'All your habits are done for today!' : 'You have $h ${h == 1 ? 'habit' : 'habits'} to go today.';
    }
    if (x.contains('countdown') || x.contains('next')) {
      final c = s.nextCountdown;
      if (c == null || c.passed) return 'You have no upcoming countdowns.';
      return '${c.title} is ${c.daysLeft == 0 ? 'today' : 'in ${c.daysLeft} days'}.';
    }
    if (x.contains('task') || x.contains('todo') || x.contains('due') || x.contains('open')) {
      if (open.isEmpty) return 'No open tasks. You are all caught up!';
      return 'You have ${open.length} open ${open.length == 1 ? 'task' : 'tasks'}: ${names(open)}${open.length > 3 ? ' and more' : ''}.';
    }
    if (RegExp(r'\b(hi|hello|hey)\b').hasMatch(x)) return 'Hello! How can I help with your day?';
    return 'I can tell you about your open tasks, overdue tasks, habits and next countdown. Try "what tasks are open?"';
  }

  Future<void> _say(String text) async {
    if (_busy) {
      CharacterBus.i.setSpeaking(false);
      await VoiceService.stop();
      if (mounted) setState(() => _busy = false);
      return;
    }
    setState(() => _busy = true);
    CharacterBus.i.setSpeaking(true, text: text);
    await VoiceService.speak(text);
    CharacterBus.i.setSpeaking(false);
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _ask() async {
    final q = _ctrl.text.trim();
    if (q.isEmpty || _thinking) return;
    FocusScope.of(context).unfocus();
    _ctrl.clear();
    setState(() {
      _thinking = true;
      _reply = '';
    });
    CharacterBus.i.setThinking(true);
    await Future.delayed(const Duration(milliseconds: 700));
    CharacterBus.i.setThinking(false);
    if (!mounted) return;
    final a = _answer(q);
    final known = !a.startsWith('I can tell you');
    CharacterBus.i.react(!known ? CharMood.confused : ((a.contains('overdue:') || a.contains(' open task')) ? CharMood.encouraging : CharMood.happy));
    setState(() {
      _thinking = false;
      _reply = a;
    });
    if (_voice && CharStyle.i.voiceOn) _say(a);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    VoiceService.stop();
    Future.microtask(() {
      CharacterBus.i.setSpeaking(false);
      CharacterBus.i.setThinking(false);
    });
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final shown = _thinking ? 'Thinking...' : (_reply.isEmpty ? _summary : _reply);
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(24, 20, 24, 20 + MediaQuery.of(context).viewInsets.bottom),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            TextButton.icon(
              onPressed: () {
                Navigator.pop(context);
                if (widget.parent.mounted) openCharacterStudio(widget.parent);
              },
              icon: const Icon(Icons.palette_outlined, size: 18),
              label: const Text('Customize'),
            ),
            const Spacer(),
            IconButton(visualDensity: VisualDensity.compact, tooltip: "Close", icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
          ]),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.55, end: 1.0),
            duration: motionReduced(context) ? Duration.zero : const Duration(milliseconds: 450),
            curve: Curves.easeOutBack,
            builder: (_, v, child) => Transform.scale(scale: v, child: Opacity(opacity: v.clamp(0.0, 1.0).toDouble(), child: child)),
            child: const CharStage(size: 140),
          ),
          VoiceWave(active: _busy, height: 24),
          SizedBox(height: 16, child: Text(_thinking ? 'Thinking...' : (_busy ? 'Speaking...' : ''), style: TextStyle(color: DT.accent, fontSize: 12, fontWeight: FontWeight.w700))),
          const SizedBox(height: 8),
          Text('DAYTIM Assistant', style: serif(context, size: 24)),
          const SizedBox(height: 6),
          Text(shown, textAlign: TextAlign.center, style: TextStyle(color: p.muted, fontSize: 15, height: 1.35)),
          const SizedBox(height: 14),
          TextField(
            controller: _ctrl,
            textInputAction: TextInputAction.send,
            onSubmitted: (_) => _ask(),
            decoration: InputDecoration(
              hintText: 'Ask: what tasks are open?',
              suffixIcon: IconButton(icon: const Icon(Icons.send), onPressed: _ask),
            ),
          ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: (_thinking || !CharStyle.i.voiceOn) ? null : () => _say(shown),
                icon: Icon(_busy ? Icons.stop : Icons.volume_up_outlined),
                label: Text(_busy ? 'Stop' : 'Hear this'),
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
          SwitchListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            value: _voice,
            activeColor: DT.accent,
            onChanged: CharStyle.i.voiceOn ? (v) => setState(() => _voice = v) : null,
            title: const Text('Speak answers'),
          ),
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