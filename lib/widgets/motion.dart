import 'package:flutter/material.dart';
import '../theme.dart';

/// True when the phone has animations turned off (Reduce Motion).
bool motionReduced(BuildContext c) => MediaQuery.maybeOf(c)?.disableAnimations ?? false;

/// Slide + subtle fade for every page. 300 ms, ease-in-out.
class DTPageTransitions extends PageTransitionsBuilder {
  const DTPageTransitions();

  @override
  Widget buildTransitions<T>(PageRoute<T> route, BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation, Widget child) {
    if (motionReduced(context)) return child;
    final curved = CurvedAnimation(parent: animation, curve: Curves.easeInOut, reverseCurve: Curves.easeInOut);
    if (route.fullscreenDialog) {
      return SlideTransition(
        position: Tween<Offset>(begin: const Offset(0, 0.08), end: Offset.zero).animate(curved),
        child: FadeTransition(opacity: curved, child: child),
      );
    }
    final back = CurvedAnimation(parent: secondaryAnimation, curve: Curves.easeInOut);
    return SlideTransition(
      position: Tween<Offset>(begin: Offset.zero, end: const Offset(-0.04, 0)).animate(back),
      child: SlideTransition(
        position: Tween<Offset>(begin: const Offset(0.08, 0), end: Offset.zero).animate(curved),
        child: FadeTransition(opacity: curved, child: child),
      ),
    );
  }
}

const dtPageTransitions = PageTransitionsTheme(builders: {
  TargetPlatform.android: DTPageTransitions(),
  TargetPlatform.iOS: DTPageTransitions(),
  TargetPlatform.windows: DTPageTransitions(),
  TargetPlatform.linux: DTPageTransitions(),
  TargetPlatform.macOS: DTPageTransitions(),
});

/// Press-down scale for cards and buttons.
class TapScale extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double scale;
  const TapScale({super.key, required this.child, this.onTap, this.scale = 0.96});
  @override
  State<TapScale> createState() => _TapScaleState();
}

class _TapScaleState extends State<TapScale> {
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
        scale: _down && !motionReduced(context) ? widget.scale : 1.0,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

/// Fade + rise when first shown. Give each item its list index for a staggered entrance.
class Reveal extends StatelessWidget {
  final Widget child;
  final int index;
  const Reveal({super.key, required this.child, this.index = 0});

  @override
  Widget build(BuildContext context) {
    if (motionReduced(context)) return child;
    final i = index > 8 ? 8 : index;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: Duration(milliseconds: 260 + i * 50),
      curve: Curves.easeOutCubic,
      builder: (context, v, c) => Opacity(opacity: v, child: Transform.translate(offset: Offset(0, 14 * (1 - v)), child: c)),
      child: child,
    );
  }
}

/// Gentle up-and-down float for empty-state icons.
class Floating extends StatefulWidget {
  final Widget child;
  const Floating({super.key, required this.child});
  @override
  State<Floating> createState() => _FloatingState();
}

class _FloatingState extends State<Floating> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (motionReduced(context)) return widget.child;
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (context, child) => Transform.translate(offset: Offset(0, -6 * Curves.easeInOut.transform(_c.value)), child: child),
    );
  }
}

/// Loading placeholder with a moving highlight.
class ShimmerBox extends StatefulWidget {
  final double? width;
  final double height;
  final double radius;
  const ShimmerBox({super.key, this.width, this.height = 16, this.radius = 10});
  @override
  State<ShimmerBox> createState() => _ShimmerBoxState();
}

class _ShimmerBoxState extends State<ShimmerBox> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final t = motionReduced(context) ? 0.5 : _c.value;
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.radius),
            gradient: LinearGradient(
              begin: Alignment(-2 + 3 * t, 0),
              end: Alignment(-1 + 3 * t, 0),
              colors: [p.border, p.card, p.border],
            ),
          ),
        );
      },
    );
  }
}

/// Keeps every tab alive (so scroll positions are kept) and slides + fades when the tab changes.
class DTTabSwitcher extends StatefulWidget {
  final int index;
  final List<Widget> children;
  const DTTabSwitcher({super.key, required this.index, required this.children});
  @override
  State<DTTabSwitcher> createState() => _DTTabSwitcherState();
}

class _DTTabSwitcherState extends State<DTTabSwitcher> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 300), value: 1);
  late final CurvedAnimation _t = CurvedAnimation(parent: _c, curve: Curves.easeInOut);
  int _dir = 1;

  @override
  void didUpdateWidget(covariant DTTabSwitcher old) {
    super.didUpdateWidget(old);
    if (old.index != widget.index) {
      _dir = widget.index > old.index ? 1 : -1;
      if (!motionReduced(context)) _c.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _t,
      child: IndexedStack(index: widget.index, children: widget.children),
      builder: (context, child) => Opacity(
        opacity: 0.35 + 0.65 * _t.value,
        child: Transform.translate(offset: Offset(_dir * 28.0 * (1 - _t.value), 0), child: child),
      ),
    );
  }
}