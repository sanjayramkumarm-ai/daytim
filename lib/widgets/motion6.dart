import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme.dart';
import 'motion.dart';
import 'motion5.dart';

/// Orange ring that fills smoothly and glows softly. value is 0 to 1.
class GlowRing extends StatelessWidget {
  final double value;
  final double size;
  final Widget? child;
  const GlowRing({super.key, required this.value, this.size = 56, this.child});

  @override
  Widget build(BuildContext context) {
    final end = value.clamp(0.0, 1.0).toDouble();
    final track = Palette.of(context).border;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: end),
      duration: motionReduced(context) ? Duration.zero : MotionPrefs.i.scale(700),
      curve: Curves.easeInOut,
      builder: (context, v, _) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: _RingPainter(v, track), child: Center(child: child)),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double t;
  final Color track;
  _RingPainter(this.t, this.track);

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width * 0.12;
    final rect = Rect.fromLTWH(w / 2, w / 2, s.width - w, s.height - w);
    canvas.drawArc(rect, 0, 2 * math.pi, false, Paint()..color = track..style = PaintingStyle.stroke..strokeWidth = w);
    if (t <= 0) return;
    final sweep = 2 * math.pi * t;
    canvas.drawArc(rect, -math.pi / 2, sweep, false,
        Paint()..color = DT.accent.withValues(alpha: 0.55)..style = PaintingStyle.stroke..strokeWidth = w..strokeCap = StrokeCap.round..maskFilter = MotionPrefs.i.pressured ? null : const MaskFilter.blur(BlurStyle.normal, 6));
    canvas.drawArc(rect, -math.pi / 2, sweep, false,
        Paint()..color = DT.accent..style = PaintingStyle.stroke..strokeWidth = w..strokeCap = StrokeCap.round);
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) => old.t != t || old.track != track;
}