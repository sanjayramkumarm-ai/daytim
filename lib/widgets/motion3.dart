import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme.dart';
import 'motion.dart';

// ───────── Smart toast: slides up, waits, slides away ─────────
OverlayEntry? _activeToast;

void showToast(BuildContext context, String message, {IconData icon = Icons.check_circle}) {
  final overlay = Overlay.maybeOf(context);
  if (overlay == null) return;
  final old = _activeToast;
  if (old != null && old.mounted) old.remove();
  late OverlayEntry entry;
  entry = OverlayEntry(builder: (_) => _Toast(
        message: message,
        icon: icon,
        onDone: () {
          if (entry.mounted) entry.remove();
          if (identical(_activeToast, entry)) _activeToast = null;
        },
      ));
  _activeToast = entry;
  overlay.insert(entry);
}

class _Toast extends StatefulWidget {
  final String message;
  final IconData icon;
  final VoidCallback onDone;
  const _Toast({required this.message, required this.icon, required this.onDone});
  @override
  State<_Toast> createState() => _ToastState();
}

class _ToastState extends State<_Toast> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 280));

  @override
  void initState() {
    super.initState();
    _run();
  }

  Future<void> _run() async {
    await _c.forward();
    await Future.delayed(const Duration(milliseconds: 1800));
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
    final reduced = motionReduced(context);
    return Positioned(
      left: 20,
      right: 20,
      bottom: MediaQuery.of(context).viewPadding.bottom + 96,
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final t = reduced ? 1.0 : Curves.easeOutCubic.transform(_c.value);
            return Opacity(
              opacity: t,
              child: Transform.translate(
                offset: Offset(0, reduced ? 0 : 24 * (1 - t)),
                child: Center(
                  child: Material(
                    color: p.card,
                    elevation: 6,
                    borderRadius: BorderRadius.circular(28),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                      decoration: BoxDecoration(border: Border.all(color: p.border), borderRadius: BorderRadius.circular(28)),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(widget.icon, color: DT.accent, size: 20),
                        const SizedBox(width: 10),
                        Flexible(child: Text(widget.message, style: const TextStyle(fontWeight: FontWeight.w700))),
                      ]),
                    ),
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

// ───────── Swipe right = complete, swipe left = Edit / Delete menu ─────────
class SwipeActions extends StatelessWidget {
  final Object id;
  final bool done;
  final VoidCallback onComplete;
  final VoidCallback onEdit;
  final Future<void> Function() onDelete;
  final Widget child;
  const SwipeActions({super.key, required this.id, required this.done, required this.onComplete, required this.onEdit, required this.onDelete, required this.child});

  Widget _bg(Alignment a, Color c, IconData icon, String label) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.symmetric(horizontal: 24),
      alignment: a,
      decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(24)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, color: Colors.white),
        const SizedBox(width: 8),
        Text(label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
      ]),
    );
  }

  Future<String?> _menu(BuildContext context) {
    final p = Palette.of(context);
    return showModalBottomSheet<String>(
      context: context,
      backgroundColor: p.card,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const SizedBox(height: 8),
          ListTile(leading: const Icon(Icons.edit_outlined, color: DT.accent), title: const Text('Edit'), onTap: () => Navigator.pop(ctx, 'edit')),
          ListTile(leading: const Icon(Icons.delete_outline, color: Colors.redAccent), title: const Text('Delete', style: TextStyle(color: Colors.redAccent)), onTap: () => Navigator.pop(ctx, 'delete')),
          const SizedBox(height: 8),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dismissible(
      key: ValueKey('swipe_$id'),
      dismissThresholds: const {DismissDirection.startToEnd: 0.4, DismissDirection.endToStart: 0.4},
      background: _bg(Alignment.centerLeft, Colors.green, done ? Icons.undo : Icons.check, done ? 'Reopen' : 'Done'),
      secondaryBackground: _bg(Alignment.centerRight, DT.accent, Icons.more_horiz, 'Edit / Delete'),
      confirmDismiss: (dir) async {
        if (dir == DismissDirection.startToEnd) {
          HapticFeedback.lightImpact();
          onComplete();
          return false;
        }
        final a = await _menu(context);
        if (a == 'edit') onEdit();
        if (a == 'delete') await onDelete();
        return false;
      },
      child: AnimatedOpacity(opacity: done ? 0.65 : 1.0, duration: const Duration(milliseconds: 300), curve: Curves.easeInOut, child: child),
    );
  }
}

// ───────── Floating add button: Event, Task, Habit and Goal fan out around it ─────────
class DTFab extends StatefulWidget {
  final void Function(int index) onPick;
  const DTFab({super.key, required this.onPick});
  @override
  State<DTFab> createState() => _DTFabState();
}

class _DTFabState extends State<DTFab> {
  final LayerLink _link = LayerLink();
  OverlayEntry? _entry;

  void _open() {
    if (_entry != null) return;
    final overlay = Overlay.maybeOf(context);
    if (overlay == null) return;
    HapticFeedback.selectionClick();
    _entry = OverlayEntry(builder: (_) => _FabMenu(link: _link, onClosed: _closed));
    overlay.insert(_entry!);
  }

  void _closed(int? pick) {
    final e = _entry;
    _entry = null;
    if (e != null && e.mounted) e.remove();
    if (pick != null) widget.onPick(pick);
  }

  @override
  void dispose() {
    final e = _entry;
    _entry = null;
    if (e != null && e.mounted) e.remove();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CompositedTransformTarget(
      link: _link,
      child: GestureDetector(onLongPress: _open, child: FloatingActionButton(
        backgroundColor: DT.accent,
        foregroundColor: Colors.white,
        shape: const CircleBorder(),
        onPressed: _open,
        child: const Icon(Icons.add, size: 30),
      )),
    );
  }
}

class _FabMenu extends StatefulWidget {
  final LayerLink link;
  final void Function(int? pick) onClosed;
  const _FabMenu({required this.link, required this.onClosed});
  @override
  State<_FabMenu> createState() => _FabMenuState();
}

class _FabMenuState extends State<_FabMenu> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 250));
  bool _closing = false;
  // label, icon, tab index in the create sheet (0 event, 1 task, 2 habit, 3 goal)
  static const _items = [
    ('Event', Icons.event_outlined, 0),
    ('Task', Icons.check_circle_outline, 1),
    ('Habit', Icons.local_fire_department_outlined, 2),
    ('Countdown', Icons.timer_outlined, 3),
  ];
  static const _angles = [-60.0, -20.0, 20.0, 60.0];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (motionReduced(context)) _c.duration = Duration.zero;
  }

  @override
  void initState() {
    super.initState();
    _c.forward();
  }

  Future<void> _close([int? pick]) async {
    if (_closing) return;
    _closing = true;
    await _c.reverse();
    widget.onClosed(pick);
  }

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
        final e = Curves.easeOutCubic.transform(_c.value).clamp(0.0, 1.0);
        final b = Curves.easeOutBack.transform(_c.value);
        return Stack(children: [
          Positioned.fill(
            child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: _close, child: ColoredBox(color: Colors.black.withValues(alpha: 0.45 * e))),
          ),
          for (var i = 0; i < _items.length; i++)
            Positioned(
              left: 0,
              top: 0,
              child: CompositedTransformFollower(
                link: widget.link,
                targetAnchor: Alignment.center,
                followerAnchor: Alignment.center,
                offset: Offset(115 * math.sin(_angles[i] * math.pi / 180) * b, -115 * math.cos(_angles[i] * math.pi / 180) * b),
                child: Opacity(
                  opacity: e,
                  child: Transform.scale(
                    scale: 0.4 + 0.6 * e,
                    child: GestureDetector(
                      onTap: () => _close(_items[i].$3),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Material(
                          color: p.card,
                          elevation: 6,
                          shape: const CircleBorder(),
                          child: SizedBox(width: 52, height: 52, child: Icon(_items[i].$2, color: DT.accent)),
                        ),
                        const SizedBox(height: 4),
                        Text(_items[i].$1, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700, decoration: TextDecoration.none)),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          Positioned(
            left: 0,
            top: 0,
            child: CompositedTransformFollower(
              link: widget.link,
              targetAnchor: Alignment.center,
              followerAnchor: Alignment.center,
              child: Material(
                color: DT.accent,
                elevation: 6,
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: _close,
                  child: SizedBox(width: 56, height: 56, child: Transform.rotate(angle: _c.value * math.pi / 4, child: const Icon(Icons.add, size: 30, color: Colors.white))),
                ),
              ),
            ),
          ),
        ]);
      },
    );
  }
}

// ───────── Skeleton shimmer shown while data loads ─────────
class SkeletonList extends StatelessWidget {
  const SkeletonList({super.key});
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const ShimmerBox(width: 160, height: 28),
        const SizedBox(height: 12),
        const ShimmerBox(width: 220, height: 14),
        const SizedBox(height: 24),
        for (var i = 0; i < 4; i++) const Padding(padding: EdgeInsets.only(bottom: 14), child: ShimmerBox(height: 72, radius: 24)),
      ]),
    );
  }
}