import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme.dart';
import 'motion.dart';

/// Swipe left/right (or press the arrow keys) to move between Today, Tasks, Habits and Insights.
/// The page changes instantly. Ignored while a text field is being edited.
class SwipeTabs extends StatelessWidget {
  final int index;
  final ValueChanged<int> onChange;
  final Widget child;
  const SwipeTabs({super.key, required this.index, required this.onChange, required this.child});

  static const order = [0, 2, 3, 5];

  bool _editing() {
    final c = FocusManager.instance.primaryFocus?.context;
    if (c == null) return false;
    return c.findAncestorWidgetOfExactType<EditableText>() != null;
  }

  void _go(int dir) {
    final pos = order.indexOf(index);
    if (pos < 0) return;
    final n = pos + dir;
    if (n < 0 || n >= order.length) return;
    HapticFeedback.selectionClick();
    onChange(order[n]);
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      autofocus: true,
      onKeyEvent: (node, e) {
        if (e is! KeyDownEvent || _editing()) return KeyEventResult.ignored;
        if (e.logicalKey == LogicalKeyboardKey.arrowRight) {
          _go(1);
          return KeyEventResult.handled;
        }
        if (e.logicalKey == LogicalKeyboardKey.arrowLeft) {
          _go(-1);
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onHorizontalDragEnd: (d) {
          if (_editing()) return;
          final v = d.primaryVelocity ?? 0;
          if (v < -500) _go(1);
          if (v > 500) _go(-1);
        },
        child: child,
      ),
    );
  }
}

/// Numbers count up from 0 (600 ms). Text like "12", "45%" or "7 days" works; other text is shown as is.
class CountUpText extends StatelessWidget {
  final String text;
  final TextStyle? style;
  const CountUpText(this.text, {super.key, this.style});

  @override
  Widget build(BuildContext context) {
    final m = RegExp(r'^(-?\d+)(.*)$').firstMatch(text);
    if (m == null || motionReduced(context)) return Text(text, style: style);
    final end = int.parse(m.group(1)!).toDouble();
    final suffix = m.group(2)!;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: end),
      duration: const Duration(milliseconds: 600),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => Text('${v.round()}$suffix', style: style),
    );
  }
}

/// A flame that gently flickers while a streak is alive.
class FlameFlicker extends StatefulWidget {
  final bool active;
  final double size;
  const FlameFlicker({super.key, this.active = true, this.size = 24});
  @override
  State<FlameFlicker> createState() => _FlameFlickerState();
}

class _FlameFlickerState extends State<FlameFlicker> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 750));

  @override
  void initState() {
    super.initState();
    if (widget.active) _c.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant FlameFlicker old) {
    super.didUpdateWidget(old);
    if (widget.active && !_c.isAnimating) _c.repeat(reverse: true);
    if (!widget.active) _c.stop();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.active ? DT.accent : Palette.of(context).muted;
    final icon = Icon(Icons.local_fire_department, size: widget.size, color: color);
    if (!widget.active || motionReduced(context)) return icon;
    return AnimatedBuilder(
      animation: _c,
      child: icon,
      builder: (context, child) {
        final t = Curves.easeInOut.transform(_c.value);
        return Transform.rotate(angle: (t - 0.5) * 0.14, child: Transform.scale(scale: 0.94 + 0.14 * t, alignment: Alignment.bottomCenter, child: child));
      },
    );
  }
}

/// Orange sand flows inside the hourglass, in a loop. For loading states.
class HourglassLoader extends StatefulWidget {
  final double size;
  const HourglassLoader({super.key, this.size = 56});
  @override
  State<HourglassLoader> createState() => _HourglassLoaderState();
}

class _HourglassLoaderState extends State<HourglassLoader> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduced = motionReduced(context);
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) => CustomPaint(
        size: Size(widget.size * 0.62, widget.size),
        painter: _HGPainter(reduced ? 0.4 : Curves.easeInOut.transform(_c.value)),
      ),
    );
  }
}

class _HGPainter extends CustomPainter {
  final double t;
  _HGPainter(this.t);

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height, mid = h / 2;
    final sand = Paint()..color = DT.accent;
    final yt = mid * t;
    final x1 = (w / 2) * (yt / mid);
    canvas.drawPath(Path()..moveTo(x1, yt)..lineTo(w - x1, yt)..lineTo(w / 2, mid)..close(), sand);
    final yb = h - mid * t;
    final hw = (w / 2) * ((yb - mid) / mid);
    canvas.drawPath(Path()..moveTo(w / 2 - hw, yb)..lineTo(w / 2 + hw, yb)..lineTo(w, h)..lineTo(0, h)..close(), sand);
    if (t < 1) canvas.drawLine(Offset(w / 2, mid), Offset(w / 2, yb), Paint()..color = DT.accent..strokeWidth = 2);
    final glass = Paint()
      ..color = DT.accent.withValues(alpha: 0.9)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(Path()..moveTo(0, 0)..lineTo(w, 0)..lineTo(w / 2, mid)..lineTo(w, h)..lineTo(0, h)..lineTo(w / 2, mid)..close(), glass);
  }

  @override
  bool shouldRepaint(covariant _HGPainter old) => old.t != t;
}

/// Waveform that moves while DAYTIM is listening or speaking: VoiceWave(active: true)
class VoiceWave extends StatefulWidget {
  final bool active;
  final Color? color;
  final int bars;
  final double height;
  const VoiceWave({super.key, required this.active, this.color, this.bars = 7, this.height = 40});
  @override
  State<VoiceWave> createState() => _VoiceWaveState();
}

class _VoiceWaveState extends State<VoiceWave> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));

  @override
  void initState() {
    super.initState();
    if (widget.active) _c.repeat();
  }

  @override
  void didUpdateWidget(covariant VoiceWave old) {
    super.didUpdateWidget(old);
    if (widget.active && !_c.isAnimating) _c.repeat();
    if (!widget.active) _c.stop();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? DT.accent;
    final still = !widget.active || motionReduced(context);
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) => SizedBox(
        height: widget.height,
        child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.center, children: [
          for (var i = 0; i < widget.bars; i++)
            Container(
              width: 5,
              margin: const EdgeInsets.symmetric(horizontal: 2.5),
              height: widget.height * (still ? 0.2 : 0.2 + 0.8 * math.sin(math.pi * ((_c.value + i * 0.14) % 1.0)).abs()),
              decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
            ),
        ]),
      ),
    );
  }
}

final Set<String> _unlockTitles = {};

/// Badge that pops in at the top of the screen: showAchievement(context, emoji: '🔥', title: '7 day streak')
void showAchievement(BuildContext context, {required String emoji, required String title, String subtitle = 'Achievement unlocked', OverlayState? on}) {
  final overlay = on ?? Overlay.maybeOf(context);
  if (overlay == null) return;
  if (!_unlockTitles.add(title)) return;
  late OverlayEntry entry;
  entry = OverlayEntry(builder: (_) => _Unlock(emoji: emoji, title: title, subtitle: subtitle, reduced: motionReduced(context), onDone: () {
        if (entry.mounted) entry.remove();
        _unlockTitles.remove(title);
      }));
  overlay.insert(entry);
}

class _Unlock extends StatefulWidget {
  final String emoji, title, subtitle;
  final bool reduced;
  final VoidCallback onDone;
  const _Unlock({required this.emoji, required this.title, required this.subtitle, required this.reduced, required this.onDone});
  @override
  State<_Unlock> createState() => _UnlockState();
}

class _UnlockState extends State<_Unlock> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: Duration(milliseconds: widget.reduced ? 1 : 600), reverseDuration: Duration(milliseconds: widget.reduced ? 1 : 300));

  @override
  void initState() {
    super.initState();
    _run();
  }

  Future<void> _run() async {
    await _c.forward();
    await Future.delayed(const Duration(milliseconds: 2200));
    if (!mounted) return;
    await _c.reverse();
    if (mounted) widget.onDone();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Positioned(
      top: MediaQuery.of(context).viewPadding.top + 20,
      left: 24,
      right: 24,
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final pop = Curves.easeOutBack.transform(_c.value);
            final glow = (math.sin(_c.value * math.pi)).clamp(0.0, 1.0);
            return Opacity(
              opacity: _c.value.clamp(0.0, 1.0),
              child: Transform.scale(
                scale: 0.6 + 0.4 * pop,
                child: Material(
                  color: p.card,
                  elevation: 8,
                  borderRadius: BorderRadius.circular(22),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                    decoration: BoxDecoration(
                      border: Border.all(color: DT.accent),
                      borderRadius: BorderRadius.circular(22),
                      boxShadow: [BoxShadow(color: DT.accent.withValues(alpha: 0.35 * glow), blurRadius: 24, spreadRadius: 2)],
                    ),
                    child: Row(children: [
                      Text(widget.emoji, style: const TextStyle(fontSize: 34)),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                          Text(widget.subtitle, style: TextStyle(color: p.muted, fontSize: 12, fontWeight: FontWeight.w600)),
                          Text(widget.title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
                        ]),
                      ),
                    ]),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}