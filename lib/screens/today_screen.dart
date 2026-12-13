import 'package:daytim/widgets/motion.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../state/prefs.dart';
import '../state/progress.dart';
import '../theme.dart';
import '../widgets/common.dart';

class TodayScreen extends StatelessWidget {
  const TodayScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final h = c.maxHeight.isFinite ? c.maxHeight : MediaQuery.of(context).size.height * 0.8;
      return SizedBox(height: h, width: double.infinity, child: const _TodayBody());
    });
  }
}

class _Ring extends CustomPainter {
  final double v;
  _Ring(this.v);
  @override
  void paint(Canvas canvas, Size size) {
    final r = Rect.fromLTWH(6, 6, size.width - 12, size.height - 12);
    final bg = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..color = Colors.white24;
    final fg = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round
      ..color = Colors.white;
    canvas.drawArc(r, 0, math.pi * 2, false, bg);
    if (v > 0) canvas.drawArc(r, -math.pi / 2, math.pi * 2 * v, false, fg);
  }

  @override
  bool shouldRepaint(covariant _Ring o) => o.v != v;
}

class _Entry {
  final int? minutes;
  final String title, sub;
  final IconData icon;
  final bool done;
  final VoidCallback? onTap;
  const _Entry(this.minutes, this.title, this.sub, this.icon, this.done, this.onTap);
}

class _TodayBody extends StatelessWidget {
  const _TodayBody();

  String _fmt(int m) => Prefs.i.timeFmt.format(DateTime(2000, 1, 1, m ~/ 60, m % 60));

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good morning';
    if (h < 17) return 'Good afternoon';
    return 'Good evening';
  }

  Widget _chip(String big, String label) => Padding(
        padding: const EdgeInsets.only(right: 18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(big, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
          Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12)),
        ]),
      );

  Widget _hero(BuildContext context, double v, String title, String sub, int habits, int tasks, int events) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFEF6A33), Color(0xFFB93A12)]),
      ),
      child: Row(children: [
        SizedBox(
          width: 104,
          height: 104,
          child: Stack(alignment: Alignment.center, children: [
            TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0, end: v),
              duration: const Duration(milliseconds: 700),
              curve: Curves.easeOutCubic,
              builder: (context, val, _) => CustomPaint(size: const Size(104, 104), painter: _Ring(val)),
            ),
            Text('${(v * 100).round()}%', style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800)),
          ]),
        ),
        const SizedBox(width: 18),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800, height: 1.15)),
            const SizedBox(height: 4),
            Text(sub, style: const TextStyle(color: Colors.white70, fontSize: 13)),
            const SizedBox(height: 14),
            Row(children: [_chip('$habits', 'Habits'), _chip('$tasks', 'Tasks'), _chip('$events', 'Events')]),
          ]),
        ),
      ]),
    );
  }

  Widget _strip(BuildContext context, Stats st) {
    final p = Palette.of(context);
    Widget cell(String emoji, String big, String label) => Expanded(
          child: Container(
            margin: const EdgeInsets.only(right: 8),
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
            decoration: BoxDecoration(color: p.card, border: Border.all(color: p.border), borderRadius: BorderRadius.circular(18)),
            child: Row(children: [
              Text(emoji, style: const TextStyle(fontSize: 24)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(big, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                  Text(label, style: TextStyle(color: p.muted, fontSize: 12)),
                ]),
              ),
            ]),
          ),
        );
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(children: [
        cell('\u{1F525}', st.streak == 0 ? '0 days' : '${st.streak} days', 'Streak'),
        cell('\u2B50', 'Level ${st.level}', '${st.xp} XP'),
      ]),
    );
  }

  Widget _overdue(BuildContext context, int n) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(color: Colors.redAccent.withOpacity(.1), border: Border.all(color: Colors.redAccent.withOpacity(.4)), borderRadius: BorderRadius.circular(16)),
      child: Row(children: [
        const Icon(Icons.warning_amber_rounded, color: Colors.redAccent),
        const SizedBox(width: 10),
        Expanded(child: Text('$n overdue ${n == 1 ? 'task' : 'tasks'} need attention', style: const TextStyle(color: Colors.redAccent, fontWeight: FontWeight.w700))),
      ]),
    );
  }

  Widget _section(BuildContext context, String t, [String? trailing]) {
    final p = Palette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 8, 0, 10),
      child: Row(children: [
        Expanded(child: Text(t, style: serif(context, size: 22))),
        if (trailing != null) Text(trailing, style: TextStyle(color: p.muted, fontSize: 13)),
      ]),
    );
  }

  Widget _row(BuildContext context, _Entry e, bool last) {
    final p = Palette.of(context);
    final dot = e.done ? Colors.green : DT.accent;
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          width: 64,
          child: Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Text(e.minutes == null ? 'Anytime' : _fmt(e.minutes!), style: TextStyle(color: p.muted, fontSize: 12, fontWeight: FontWeight.w600)),
          ),
        ),
        SizedBox(
          width: 22,
          child: Column(children: [
            const SizedBox(height: 17),
            Container(width: 12, height: 12, decoration: BoxDecoration(color: dot, shape: BoxShape.circle)),
            Expanded(child: last ? const SizedBox() : Container(width: 2, color: p.border)),
          ]),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: e.onTap,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(color: p.card, border: Border.all(color: p.border), borderRadius: BorderRadius.circular(16)),
                child: Row(children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(color: dot.withOpacity(.12), shape: BoxShape.circle),
                    child: Icon(e.icon, size: 20, color: dot),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(e.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, decoration: e.done ? TextDecoration.lineThrough : null)),
                      Text(e.sub, style: TextStyle(color: p.muted, fontSize: 12)),
                    ]),
                  ),
                  if (e.onTap != null)
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 260),
                      switchInCurve: Curves.easeOutBack,
                      transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
                      child: Icon(e.done ? Icons.check_circle : Icons.radio_button_unchecked, key: ValueKey(e.done), color: e.done ? Colors.green : p.muted),
                    )
                  else if (e.done)
                    const Icon(Icons.check_circle, color: Colors.green),
                ]),
              ),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _mood(BuildContext context) {
    final p = Palette.of(context);
    return ListenableBuilder(
      listenable: Progress.i,
      builder: (context, _) {
        final cur = Progress.i.moods[dayKey(DateTime.now())];
        return DTCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('How are you feeling?', style: serif(context, size: 20)),
            const SizedBox(height: 12),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              for (var i = 0; i < 5; i++)
                GestureDetector(
                  onTap: () async {
                    final err = await Progress.i.setMood(i + 1);
                    if (err != null && context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not save mood: $err')));
                  },
                  child: Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: cur == i + 1 ? DT.accent.withOpacity(.15) : null,
                      border: Border.all(color: cur == i + 1 ? DT.accent : p.border, width: cur == i + 1 ? 2.5 : 1),
                    ),
                    child: Center(child: Text(Progress.moodEmoji[i], style: const TextStyle(fontSize: 26))),
                  ),
                ),
            ]),
          ]),
        );
      },
    );
  }

  Widget _countdown(BuildContext context, AppState s) {
    final c = s.nextCountdown;
    if (c == null) return const SizedBox.shrink();
    final p = Palette.of(context);
    final days = dateOnly(c.target).difference(dateOnly(DateTime.now())).inDays;
    return DTCard(
      child: Row(children: [
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(color: DT.accent.withOpacity(.12), borderRadius: BorderRadius.circular(16)),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text('$days', style: const TextStyle(color: DT.accent, fontSize: 20, fontWeight: FontWeight.w800)),
            const Text('days', style: TextStyle(color: DT.accent, fontSize: 10)),
          ]),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Next countdown', style: TextStyle(color: p.muted, fontSize: 12)),
            Text(c.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
            Text(DateFormat('EEE, d MMM').format(c.target), style: TextStyle(color: p.muted, fontSize: 13)),
          ]),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final p = Palette.of(context);
    final now = DateTime.now();
    final today = dateOnly(now);

    final events = s.eventsOn(today).toList();
    final tasks = s.tasks.where((t) => t.due != null && sameDay(t.due!, today)).toList();
    final habits = s.habits.where((h) => !h.paused && h.scheduledOn(today)).toList();
    final overdue = s.tasks.where((t) => !t.done && t.due != null && dateOnly(t.due!).isBefore(today)).length;

    final habitsDone = habits.where((h) => s.habitDone(h.id, today)).length;
    final tasksDone = tasks.where((t) => t.done).length;
    final total = habits.length + tasks.length;
    final done = habitsDone + tasksDone;
    final v = total == 0 ? 0.0 : done / total;

    final String heroTitle = total == 0 ? 'A clear day' : (done == total ? 'All done for today' : '${total - done} left today');
    final String heroSub = total == 0 ? 'Nothing due. Add a task or habit.' : '$done of $total habits and tasks completed';

    final entries = <_Entry>[];
    for (final e in events) {
      final at = e.onDay(today);
      entries.add(_Entry(at.hour * 60 + at.minute, e.title, 'Event', Icons.event, false, null));
    }
    for (final t in tasks) {
      final m = t.dueMinutes;
      entries.add(_Entry(m, t.title, 'Task', Icons.checklist, t.done, null));
    }
    for (final h in habits) {
      entries.add(_Entry(h.remindTime, h.title, 'Habit \u00b7 ${h.repeatLabel}', Icons.local_fire_department_outlined, s.habitDone(h.id, today), () => s.toggleHabit(h)));
    }
    entries.sort((a, b) => (a.minutes ?? 100000).compareTo(b.minutes ?? 100000));

    final first = (('${s.name ?? ''}').trim().split(' ').first);
    final st = Progress.stats(s);

    return ListView(
      padding: const EdgeInsets.fromLTRB(0, 4, 0, 130),
      children: [
        Text(_greeting(), style: TextStyle(color: p.muted, fontSize: 16)),
        Text(first.isEmpty ? 'Today' : first, style: serif(context, size: 34)),
        const SizedBox(height: 2),
        Text(DateFormat('EEEE, d MMMM').format(today), style: TextStyle(color: p.muted, fontWeight: FontWeight.w600)),
        const SizedBox(height: 16),
        _hero(context, v, heroTitle, heroSub, habits.length, tasks.length, events.length),
        if (overdue > 0) _overdue(context, overdue),
        _strip(context, st),
        _section(context, "Today's timeline", entries.isEmpty ? null : '${entries.length} items'),
        if (entries.isEmpty)
          DTCard(child: Text('Nothing planned for today. Tap + to add an event, task or habit.', style: TextStyle(color: p.muted))),
        for (var i = 0; i < entries.length; i++) _row(context, entries[i], i == entries.length - 1),
        const SizedBox(height: 4),
        _mood(context),
        _countdown(context, s),
      ],
    );
  }
}