import '../widgets/character.dart';
import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/notification_service.dart';
import '../services/voice_service.dart';
import '../theme.dart';
import '../widgets/motion.dart';
import '../widgets/motion4.dart';

const _bg = Color(0xFF0A0908);

class CallScreen extends StatefulWidget {
  final int id;
  final String title, body, mode, speech;
  final String? file, taskId, habitId;
  final int? due;
  const CallScreen({
    super.key,
    required this.id,
    required this.title,
    required this.body,
    required this.speech,
    this.mode = 'tts',
    this.file,
    this.taskId,
    this.habitId,
    this.due,
  });
  @override
  State<CallScreen> createState() => _CallScreenState();
}

class _CallScreenState extends State<CallScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))..repeat();
  Timer? _auto;
  bool _answered = false, _speaking = false, _done = false, _closing = false, _completed = false;

  @override
  void initState() {
    super.initState();
    VoiceService.warmUp();
  }

  @override
  void dispose() {
    _auto?.cancel();
    _c.dispose();
    super.dispose();
  }

  Future<bool> _play() async {
    try {
      final f = widget.file;
      if (widget.mode == 'rec' && f != null && File(f).existsSync()) {
        await VoiceService.playFile(f);
        return true;
      }
      return await VoiceService.speak(widget.speech);
    } catch (_) {
      return false;
    }
  }

  void _armAutoClose() {
    _auto?.cancel();
    _auto = Timer(const Duration(seconds: 6), _end);
  }

  Future<void> _answer() async {
    if (_answered) return;
    HapticFeedback.mediumImpact();
    setState(() {
      _answered = true;
      _speaking = true;
    });
    NotificationService.dismiss(widget.id); // stops the ringtone, not awaited so speaking starts at once
    final ok = await _play();
    if (!mounted || _closing) return; // hung up in the middle: task is not completed
    setState(() => _speaking = false);
    if (ok && !_completed && (widget.taskId != null || widget.habitId != null)) {
      _completed = true;
      setState(() => _done = true);
      _c.stop();
      if (widget.taskId != null) {
        await NotificationService.completeTask(widget.taskId!, widget.title);
      } else {
        await NotificationService.completeHabit(widget.habitId!, widget.title);
      }
    }
    if (!mounted || _closing) return;
    _armAutoClose();
  }

  Future<void> _replay() async {
    if (_speaking || _closing) return;
    _auto?.cancel();
    if (!_c.isAnimating) _c.repeat();
    setState(() => _speaking = true);
    await _play();
    if (!mounted || _closing) return;
    setState(() => _speaking = false);
    _armAutoClose();
  }

  Future<void> _end() async {
    if (_closing) return;
    _closing = true;
    if (!_answered) CharacterBus.i.react(CharMood.concerned);
    _auto?.cancel();
    VoiceService.stop();
    NotificationService.dismiss(widget.id);
    if (mounted) Navigator.of(context).pop();
    if (NotificationService.closeAfterCall) {
      NotificationService.closeAfterCall = false;
      await Future.delayed(const Duration(milliseconds: 150));
      SystemNavigator.pop();
    }
  }

  Future<void> _stopReminders() async {
    if (widget.taskId != null) await NotificationService.stopCalls(widget.taskId!, widget.due);
    await _end();
  }

  String get _status {
    if (!_answered) return 'Incoming Reminder';
    if (_speaking) return 'DAYTIM is speaking...';
    if (_done) return 'Completed';
    return 'Reminder finished';
  }

  Widget _round(IconData icon, String label, Color color, VoidCallback? onTap, {double size = 74, bool glow = false}) {
    return Opacity(
      opacity: onTap == null ? 0.35 : 1,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color,
            boxShadow: glow ? [BoxShadow(color: color.withValues(alpha: 0.55), blurRadius: 24, spreadRadius: 2)] : null,
          ),
          child: Material(
            color: Colors.transparent,
            shape: const CircleBorder(),
            child: InkWell(customBorder: const CircleBorder(), onTap: onTap, child: Icon(icon, color: Colors.white, size: size * 0.45)),
          ),
        ),
        const SizedBox(height: 10),
        Text(label, style: const TextStyle(color: Colors.white70, fontSize: 14, fontWeight: FontWeight.w600)),
      ]),
    );
  }

  Widget _avatar(double size, bool reduced) {
    final area = size * 2.1;
    return SizedBox(
      width: area,
      height: area,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final t = reduced ? 0.0 : _c.value;
          final shake = (!_answered && !reduced && t < 0.35) ? math.sin(t / 0.35 * math.pi * 6) * 0.07 : 0.0;
          final glow = 0.25 + 0.2 * math.sin(t * math.pi * 2).abs();
          return Stack(alignment: Alignment.center, children: [
            if (!_done) CustomPaint(size: Size.square(area), painter: _Ripples(t, size, reduced)),
            Transform.rotate(
              angle: shake,
              child: Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF1C1612),
                  border: Border.all(color: _done ? Colors.green : DT.accent, width: 2.5),
                  boxShadow: [BoxShadow(color: (_done ? Colors.green : DT.accent).withValues(alpha: glow), blurRadius: 36, spreadRadius: 4)],
                ),
                child: CustomPaint(painter: _Hourglass(_speaking ? Curves.easeInOut.transform(t) : 0.35)),
              ),
            ),
            Positioned(
              right: area / 2 - size / 2 - 4,
              bottom: area / 2 - size / 2 - 4,
              child: AnimatedScale(
                scale: _done ? 1 : 0,
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeOutBack,
                child: Container(
                  width: size * 0.3,
                  height: size * 0.3,
                  decoration: BoxDecoration(color: Colors.green, shape: BoxShape.circle, border: Border.all(color: _bg, width: 3)),
                  child: Icon(Icons.check, color: Colors.white, size: size * 0.18),
                ),
              ),
            ),
          ]);
        },
      ),
    );
  }

  Widget _incomingInfo() {
    return Column(key: const ValueKey('in-info'), mainAxisSize: MainAxisSize.min, children: [
      Text(widget.habitId != null ? 'HABIT' : 'TASK', style: const TextStyle(color: Colors.white38, fontSize: 12, letterSpacing: 2, fontWeight: FontWeight.w700)),
      const SizedBox(height: 6),
      Text(widget.title, textAlign: TextAlign.center, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w700)),
      const SizedBox(height: 8),
      const Text('is calling you...', style: TextStyle(color: Colors.white54, fontSize: 15)),
    ]);
  }

  Widget _activeInfo() {
    final msg = widget.mode == 'rec' ? 'Playing your voice message' : widget.speech;
    return Column(key: const ValueKey('active-info'), mainAxisSize: MainAxisSize.min, children: [
      Text(widget.title, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w700)),
      const SizedBox(height: 14),
      VoiceWave(active: _speaking, height: 44),
      const SizedBox(height: 14),
      Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.06), borderRadius: BorderRadius.circular(18), border: Border.all(color: Colors.white12)),
        child: Text(msg, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70, fontSize: 16, height: 1.35)),
      ),
    ]);
  }

  Widget _incomingActions(bool reduced) {
    return Column(key: const ValueKey('in-actions'), mainAxisSize: MainAxisSize.min, children: [
      Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
        _round(Icons.call_end, 'Decline', Colors.redAccent, _end),
        AnimatedBuilder(
          animation: _c,
          builder: (context, child) => Transform.scale(scale: reduced ? 1.0 : 1 + 0.05 * math.sin(_c.value * math.pi * 2).abs(), child: child),
          child: _round(Icons.call, 'Respond', Colors.green, _answer, glow: true),
        ),
      ]),
      if (widget.taskId != null) ...[
        const SizedBox(height: 22),
        OutlinedButton.icon(
          onPressed: _stopReminders,
          icon: const Icon(Icons.notifications_off_outlined),
          label: const Text('Stop reminders', style: TextStyle(fontSize: 15)),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(double.infinity, 52),
            foregroundColor: Colors.white70,
            side: const BorderSide(color: Colors.white24),
            shape: const StadiumBorder(),
          ),
        ),
      ],
    ]);
  }

  Widget _activeActions() {
    return Row(key: const ValueKey('active-actions'), mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
      _round(Icons.replay, 'Replay', DT.accent, _speaking ? null : _replay),
      _round(Icons.call_end, 'End call', Colors.redAccent, _end),
    ]);
  }

  Widget _fade(Widget child, bool reduced) => AnimatedSwitcher(
        duration: reduced ? Duration.zero : const Duration(milliseconds: 300),
        switchInCurve: Curves.easeOut,
        switchOutCurve: Curves.easeIn,
        child: child,
      );

  @override
  Widget build(BuildContext context) {
    final reduced = motionReduced(context);
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: _bg,
        body: Container(
          decoration: const BoxDecoration(gradient: RadialGradient(center: Alignment(0, -0.35), radius: 1.1, colors: [Color(0xFF2A1308), _bg])),
          child: SafeArea(
            child: LayoutBuilder(builder: (context, box) {
              final avatar = math.min(box.maxWidth * 0.4, box.maxHeight * 0.2).clamp(92.0, 160.0).toDouble();
              return SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: box.maxHeight),
                  child: IntrinsicHeight(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(28, 24, 28, 28),
                      child: Column(children: [
                        _fade(Text(_status, key: ValueKey(_status), style: TextStyle(color: _done ? Colors.greenAccent : Colors.white54, fontSize: 16, letterSpacing: 0.5)), reduced),
                        const SizedBox(height: 10),
                        const Text('DAYTIM', style: TextStyle(color: Colors.white, fontSize: 40, fontWeight: FontWeight.w800, letterSpacing: 4)),
                        const SizedBox(height: 2),
                        const Text('Personal Assistant', style: TextStyle(color: DT.accent, fontSize: 15, fontWeight: FontWeight.w600, letterSpacing: 1)),
                        const Spacer(),
                        _avatar(avatar, reduced),
                        const Spacer(),
                        _fade(_answered ? _activeInfo() : _incomingInfo(), reduced),
                        const Spacer(),
                        _fade(_answered ? _activeActions() : _incomingActions(reduced), reduced),
                      ]),
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}

/// Orange rings that spread outward from the avatar, like sound waves.
class _Ripples extends CustomPainter {
  final double t, avatar;
  final bool still;
  _Ripples(this.t, this.avatar, this.still);

  @override
  void paint(Canvas canvas, Size s) {
    if (still) return;
    final c = s.center(Offset.zero);
    final start = avatar / 2, end = s.shortestSide / 2;
    for (var i = 0; i < 3; i++) {
      final p = (t + i / 3) % 1.0;
      final r = start + (end - start) * p;
      canvas.drawCircle(c, r, Paint()..style = PaintingStyle.stroke..strokeWidth = 2..color = DT.accent.withValues(alpha: (1 - p) * 0.4));
    }
  }

  @override
  bool shouldRepaint(covariant _Ripples old) => old.t != t || old.avatar != avatar || old.still != still;
}

/// DAYTIM hourglass. t is how far the sand has run (0 to 1).
class _Hourglass extends CustomPainter {
  final double t;
  _Hourglass(this.t);

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width * 0.42, h = s.height * 0.58;
    canvas.translate((s.width - w) / 2, (s.height - h) / 2);
    final mid = h / 2;
    final sand = Paint()..color = DT.accent;
    final yt = mid * t;
    final x1 = (w / 2) * (yt / mid);
    canvas.drawPath(Path()..moveTo(x1, yt)..lineTo(w - x1, yt)..lineTo(w / 2, mid)..close(), sand);
    final yb = h - mid * t;
    final hw = (w / 2) * ((yb - mid) / mid);
    canvas.drawPath(Path()..moveTo(w / 2 - hw, yb)..lineTo(w / 2 + hw, yb)..lineTo(w, h)..lineTo(0, h)..close(), sand);
    if (t < 1) canvas.drawLine(Offset(w / 2, mid), Offset(w / 2, yb), Paint()..color = DT.accent..strokeWidth = 2);
    canvas.drawPath(
      Path()..moveTo(0, 0)..lineTo(w, 0)..lineTo(w / 2, mid)..lineTo(w, h)..lineTo(0, h)..lineTo(w / 2, mid)..close(),
      Paint()..color = DT.accent..style = PaintingStyle.stroke..strokeWidth = 3..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _Hourglass old) => old.t != t;
}