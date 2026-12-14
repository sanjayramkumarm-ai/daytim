import 'package:flutter/material.dart';
import '../theme.dart';
import 'motion.dart';

class HourglassSplash extends StatefulWidget {
  final VoidCallback onDone;
  const HourglassSplash({super.key, required this.onDone});
  @override
  State<HourglassSplash> createState() => _HourglassSplashState();
}

class _HourglassSplashState extends State<HourglassSplash> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2200));

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (motionReduced(context)) {
        widget.onDone();
        return;
      }
      _c.forward().whenComplete(() {
        if (mounted) widget.onDone();
      });
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: Center(
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final t = Curves.easeInOut.transform(_c.value);
            final fade = (_c.value * 3).clamp(0.0, 1.0);
            return Opacity(
              opacity: fade,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                CustomPaint(size: const Size(80, 120), painter: _HourglassPainter(t)),
                const SizedBox(height: 22),
                const Text('DayTim', style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800)),
              ]),
            );
          },
        ),
      ),
    );
  }
}

class _HourglassPainter extends CustomPainter {
  final double t;
  _HourglassPainter(this.t);

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height, mid = h / 2;
    final sand = Paint()..color = DT.accent;
    // top sand
    final yt = mid * t;
    final x1 = (w / 2) * (yt / mid);
    canvas.drawPath(Path()..moveTo(x1, yt)..lineTo(w - x1, yt)..lineTo(w / 2, mid)..close(), sand);
    // bottom sand
    final yb = h - mid * t;
    final hw = (w / 2) * ((yb - mid) / mid);
    canvas.drawPath(Path()..moveTo(w / 2 - hw, yb)..lineTo(w / 2 + hw, yb)..lineTo(w, h)..lineTo(0, h)..close(), sand);
    // falling stream
    if (t < 1) {
      canvas.drawLine(Offset(w / 2, mid), Offset(w / 2, yb), Paint()..color = DT.accent..strokeWidth = 2);
    }
    // glass outline
    final glass = Paint()
      ..color = DT.accent.withValues(alpha: 0.9)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(
      Path()
        ..moveTo(0, 0)..lineTo(w, 0)..lineTo(w / 2, mid)..lineTo(w, h)..lineTo(0, h)..lineTo(w / 2, mid)..close(),
      glass,
    );
  }

  @override
  bool shouldRepaint(covariant _HourglassPainter old) => old.t != t;
}