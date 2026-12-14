import 'package:daytim/widgets/motion5.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme.dart';
import 'motion.dart';

/// Zoom + fade page transition. Uses the route's own duration (300 ms).
class DTZoomTransitions extends PageTransitionsBuilder {
  const DTZoomTransitions();

  @override
  Duration get transitionDuration => MotionPrefs.i.scale(300);

  @override
  Duration get reverseTransitionDuration => MotionPrefs.i.scale(300);

  @override
  Widget buildTransitions<T>(PageRoute<T> route, BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation, Widget child) {
    if (motionReduced(context)) return child;
    final m = MotionPrefs.i;
    if (route.fullscreenDialog) {
      final c = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
      return SlideTransition(
        position: Tween<Offset>(begin: Offset(0, 0.06 * m.amount), end: Offset.zero).animate(c),
        child: FadeTransition(opacity: c, child: child),
      );
    }
    final curved = CurvedAnimation(parent: animation, curve: Curves.easeInOut, reverseCurve: Curves.easeInOut);
    final back = CurvedAnimation(parent: secondaryAnimation, curve: Curves.easeInOut);
    final amt = m.amount;
    final zoomFrom = 1 - 0.06 * amt;
    final underTo = 1 - 0.03 * amt;
    final slideFrom = 0.08 * amt;

    Widget zoom(Widget c) => ScaleTransition(scale: Tween<double>(begin: zoomFrom, end: 1).animate(curved), child: c);
    Widget slide(Widget c) => SlideTransition(position: Tween<Offset>(begin: Offset(slideFrom, 0), end: Offset.zero).animate(curved), child: c);

    Widget page;
    switch (m.style) {
      case MotionStyle.fade:
        page = FadeTransition(opacity: curved, child: child);
        break;
      case MotionStyle.slide:
        page = slide(FadeTransition(opacity: curved, child: child));
        break;
      case MotionStyle.mixed:
        page = slide(zoom(FadeTransition(opacity: curved, child: child)));
        break;
      case MotionStyle.zoom:
        page = zoom(FadeTransition(opacity: curved, child: child));
        break;
    }
    if (m.style == MotionStyle.fade) return page;
    return ScaleTransition(scale: Tween<double>(begin: 1, end: underTo).animate(back), child: page);
  }
}
const dtZoomPageTransitions = PageTransitionsTheme(builders: {
  TargetPlatform.android: DTZoomTransitions(),
  TargetPlatform.iOS: DTZoomTransitions(),
  TargetPlatform.windows: DTZoomTransitions(),
  TargetPlatform.linux: DTZoomTransitions(),
  TargetPlatform.macOS: DTZoomTransitions(),
});

/// Button tap: scales down, then bounces back (150 ms).
class BounceTap extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  const BounceTap({super.key, required this.child, this.onTap});
  @override
  State<BounceTap> createState() => _BounceTapState();
}

class _BounceTapState extends State<BounceTap> {
  bool _down = false;
  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _set(true),
      onTapUp: (_) => _set(false),
      onTapCancel: () => _set(false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _down && !motionReduced(context) ? 0.94 : 1.0,
        duration: MotionPrefs.i.scale(150),
        curve: _down ? Curves.easeOut : Curves.easeOutBack,
        child: widget.child,
      ),
    );
  }
}

/// A card or form that grows into view (250 ms). Use for new goals, new tasks, forms.
class ExpandIn extends StatelessWidget {
  final Widget child;
  final Alignment alignment;
  const ExpandIn({super.key, required this.child, this.alignment = Alignment.topCenter});

  @override
  Widget build(BuildContext context) {
    if (motionReduced(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: MotionPrefs.i.scale(250),
      curve: Curves.easeOutCubic,
      builder: (context, v, c) => Opacity(
        opacity: v,
        child: Transform.scale(scale: 0.88 + 0.12 * v, alignment: alignment, child: c),
      ),
      child: child,
    );
  }
}

/// Animated tick that draws itself (350 ms).
class AnimatedTick extends StatelessWidget {
  final bool done;
  final double size;
  final Color color;
  const AnimatedTick({super.key, required this.done, this.size = 22, this.color = Colors.white});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: done ? 1 : 0),
      duration: motionReduced(context) ? Duration.zero : MotionPrefs.i.scale(350),
      curve: Curves.easeOut,
      builder: (context, v, _) => CustomPaint(size: Size.square(size), painter: _TickPainter(v, color)),
    );
  }
}

class _TickPainter extends CustomPainter {
  final double t;
  final Color color;
  _TickPainter(this.t, this.color);

  @override
  void paint(Canvas canvas, Size s) {
    if (t <= 0) return;
    final path = Path()
      ..moveTo(s.width * 0.2, s.height * 0.55)
      ..lineTo(s.width * 0.43, s.height * 0.76)
      ..lineTo(s.width * 0.8, s.height * 0.3);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = s.width * 0.12
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (final m in path.computeMetrics()) {
      canvas.drawPath(m.extractPath(0, m.length * t), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _TickPainter old) => old.t != t || old.color != color;
}

/// Pull to refresh in the DayTim colour. The child must be scrollable (ListView etc).
class DTRefresh extends StatelessWidget {
  final Future<void> Function() onRefresh;
  final Widget child;
  const DTRefresh({super.key, required this.onRefresh, required this.child});

  @override
  Widget build(BuildContext context) => RefreshIndicator(color: DT.accent, onRefresh: onRefresh, child: child);
}

/// Subtle celebration (900 ms). Call: showCelebration(context, message: '7 day streak!')
void showCelebration(BuildContext context, {String message = 'Nice work!'}) {
  if (motionReduced(context)) return;
  final overlay = Overlay.maybeOf(context);
  if (overlay == null) return;
  late OverlayEntry entry;
  entry = OverlayEntry(builder: (_) => _Burst(message: message, onDone: () => entry.remove()));
  overlay.insert(entry);
}

class _Burst extends StatefulWidget {
  final String message;
  final VoidCallback onDone;
  const _Burst({required this.message, required this.onDone});
  @override
  State<_Burst> createState() => _BurstState();
}

class _BurstState extends State<_Burst> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  @override
  void initState() {
    super.initState();
    _c.forward().whenComplete(() {
      if (mounted) widget.onDone();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Material(
        type: MaterialType.transparency,
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final t = _c.value;
            final pop = Curves.easeOutBack.transform(math.min(1.0, t * 3));
            final fade = t < 0.7 ? 1.0 : (1 - (t - 0.7) / 0.3);
            return Stack(children: [
              Positioned.fill(child: CustomPaint(painter: _BurstPainter(t))),
              Center(
                child: Opacity(
                  opacity: fade.clamp(0.0, 1.0),
                  child: Transform.scale(
                    scale: pop,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                      decoration: BoxDecoration(color: DT.accent, borderRadius: BorderRadius.circular(30)),
                      child: Text(widget.message, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
                    ),
                  ),
                ),
              ),
            ]);
          },
        ),
      ),
    );
  }
}

class _BurstPainter extends CustomPainter {
  final double t;
  _BurstPainter(this.t);
  static const _colors = [Color(0xFFFF8A3D), Color(0xFFFFC857), Color(0xFF4CD39B), Color(0xFF6C9CFF)];

  @override
  void paint(Canvas canvas, Size s) {
    final c = Offset(s.width / 2, s.height / 2);
    final e = Curves.easeOutCubic.transform(t);
    for (var i = 0; i < 24; i++) {
      final a = i * 2 * math.pi / 24;
      final d = (60 + (i % 3) * 35) * e;
      final p = Paint()..color = _colors[i % _colors.length].withValues(alpha: (1 - t).clamp(0.0, 1.0));
      canvas.drawCircle(c + Offset(math.cos(a) * d, math.sin(a) * d), 5 * (1 - t * 0.5), p);
    }
  }

  @override
  bool shouldRepaint(covariant _BurstPainter old) => old.t != t;
}

/// Collapses and fades its child when gone is true (used for deleting cards).
class ShrinkOut extends StatelessWidget {
  final bool gone;
  final Widget child;
  const ShrinkOut({super.key, required this.gone, required this.child});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 1, end: gone ? 0.0 : 1.0),
      duration: motionReduced(context) ? Duration.zero : MotionPrefs.i.scale(250),
      curve: Curves.easeInOut,
      builder: (context, v, c) => ClipRect(
        child: Align(
          alignment: Alignment.topCenter,
          heightFactor: v,
          child: Opacity(opacity: v, child: Transform.scale(scale: 0.92 + 0.08 * v, child: c)),
        ),
      ),
      child: child,
    );
  }
}