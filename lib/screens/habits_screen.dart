import 'package:daytim/widgets/motion4.dart';
import 'package:daytim/widgets/motion2.dart';
import 'package:daytim/widgets/motion.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../state/habit_stats.dart';
import '../state/prefs.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/create_sheet.dart';
import 'habit_detail_screen.dart';

class _HabitsBody extends StatelessWidget {
  const _HabitsBody();

  String _time(int m) => Prefs.i.timeFmt.format(DateTime(2000, 1, 1, m ~/ 60, m % 60));

  Widget _badge(String t, Color c) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: c.withOpacity(.15), borderRadius: BorderRadius.circular(20)),
        child: Text(t, style: TextStyle(color: c, fontWeight: FontWeight.w700, fontSize: 12)),
      );

  Widget _card(BuildContext context, AppState s, Habit h, {required bool dueToday}) {
    final p = Palette.of(context);
    final tickable = dueToday && !h.paused;
    final done = tickable && s.habitDone(h.id, DateTime.now());
    final sub = [if (h.remindTime != null) _time(h.remindTime!), h.repeatLabel].join(' \u00b7 ');
    final Widget badge = h.paused
        ? _badge('Paused', Colors.amber)
        : (!dueToday ? _badge('Not today', p.muted) : (done ? _badge('Completed', Colors.green) : _badge('Pending', p.muted)));
    return DTCard(
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => HabitDetailScreen(habitId: h.id))),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(children: [
        if (tickable)
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              final td = dateOnly(DateTime.now());
              final last = !done && s.habits.where((x) => !x.paused && x.scheduledOn(td) && x.id != h.id && !s.habitDone(x.id, td)).isEmpty;
              s.toggleHabit(h);
              if (last) showCelebration(context, message: 'All habits done!');
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeInOut,
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: done ? DT.accent : null,
                border: Border.all(color: done ? DT.accent : p.muted, width: 2),
                borderRadius: BorderRadius.circular(9),
              ),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 260),
                switchInCurve: Curves.easeOutBack,
                transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
                child: done
                    ? const Icon(Icons.check, key: ValueKey('on'), size: 20, color: Colors.white)
                    : const SizedBox(key: ValueKey('off')),
              ),
            ),
          )
        else
          Icon(h.paused ? Icons.pause_circle_outline : Icons.event_busy_outlined, color: p.muted, size: 30),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
              h.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 17,
                decoration: done ? TextDecoration.lineThrough : null,
                color: tickable ? null : p.muted,
              ),
            ),
            const SizedBox(height: 2),
            Text(sub, style: TextStyle(color: p.muted, fontSize: 13)),
          ]),
        ),
        const SizedBox(width: 8),
        badge,
      ]),
    );
  }

  Widget _stat(BuildContext context, String big, String label) {
    final p = Palette.of(context);
    return Expanded(
      child: Column(children: [
        CountUpText(big, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
        const SizedBox(height: 2),
        Text(label, textAlign: TextAlign.center, style: TextStyle(color: p.muted, fontSize: 12)),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final p = Palette.of(context);
    final today = dateOnly(DateTime.now());
    final active = s.habits.where((h) => !h.paused).toList();
    final due = active.where((h) => h.scheduledOn(today)).toList()
      ..sort((a, b) => (a.remindTime ?? 99999).compareTo(b.remindTime ?? 99999));
    final later = active.where((h) => !h.scheduledOn(today)).toList();
    final paused = s.habits.where((h) => h.paused).toList();
    final done = due.where((h) => s.habitDone(h.id, today)).length;
    final pct = due.isEmpty ? 0 : (done * 100 / due.length).round();

    var done30 = 0, sched30 = 0, streak = 0;
    for (final h in active) {
      final st = habitStat(s, h);
      done30 += st.done30;
      sched30 += st.scheduled30;
      if (st.streak > streak) streak = st.streak;
    }
    final rate = sched30 == 0 ? 0 : (done30 * 100 / sched30).round();

    return ListView(
      padding: const EdgeInsets.fromLTRB(0, 4, 0, 130),
      children: [
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('My Habits', style: serif(context, size: 32)),
              Text('Build better routines, one day at a time.', style: TextStyle(color: p.muted)),
            ]),
          ),
          _badge('Today', Colors.green),
        ]),
        const SizedBox(height: 4),
        Text(DateFormat('EEEE, d MMMM').format(today), style: TextStyle(color: p.muted, fontWeight: FontWeight.w600)),
        const SizedBox(height: 14),
        DTCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text("Today's Progress", style: serif(context, size: 20)),
            const SizedBox(height: 6),
            Text('$done/${due.length}', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: TweenAnimationBuilder<double>(tween: Tween<double>(begin: 0, end: due.isEmpty ? 0.0 : done / due.length), duration: motionReduced(context) ? Duration.zero : const Duration(milliseconds: 500), curve: Curves.easeInOut, builder: (context, v, _) => LinearProgressIndicator(
                value: v,
                minHeight: 10,
                backgroundColor: p.border,
                valueColor: const AlwaysStoppedAnimation(DT.accent)),
              ),
            ),
            const SizedBox(height: 8),
            Text(due.isEmpty ? 'No habits scheduled today' : '$pct% habits completed', style: TextStyle(color: p.muted)),
          ]),
        ),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: Text('Your Daily Habits', style: serif(context, size: 22))),
          TextButton(onPressed: () => showCreateSheet(context, initial: 2), child: const Text('+ Add Habit')),
        ]),
        const SizedBox(height: 6),
        if (s.habits.isEmpty)
          DTCard(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Column(children: [
                const Floating(child: Icon(Icons.local_fire_department_outlined, size: 44, color: DT.accent)),
                const SizedBox(height: 8),
                const Text('No habits yet', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
                const SizedBox(height: 4),
                Text('Create your first habit, for example "Drink Water" every day at 10:00 AM.', textAlign: TextAlign.center, style: TextStyle(color: p.muted)),
              ]),
            ),
          ),
        if (s.habits.isNotEmpty && due.isEmpty)
          Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text('Nothing is scheduled for today.', style: TextStyle(color: p.muted))),
        for (final h in due) _card(context, s, h, dueToday: true),
        if (later.isNotEmpty) ...[
          Padding(padding: const EdgeInsets.fromLTRB(4, 14, 4, 8), child: Text('Not scheduled today', style: TextStyle(color: p.muted, fontWeight: FontWeight.w600))),
          for (final h in later) _card(context, s, h, dueToday: false),
        ],
        if (paused.isNotEmpty) ...[
          Padding(padding: const EdgeInsets.fromLTRB(4, 14, 4, 8), child: Text('Paused', style: TextStyle(color: p.muted, fontWeight: FontWeight.w600))),
          for (final h in paused) _card(context, s, h, dueToday: h.scheduledOn(today)),
        ],
        const SizedBox(height: 16),
        SizedBox(
          height: 56,
          child: FilledButton(
            onPressed: () => showCreateSheet(context, initial: 2),
            style: FilledButton.styleFrom(backgroundColor: DT.accent, foregroundColor: Colors.white, shape: const StadiumBorder()),
            child: const Text('+ Create New Habit', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          ),
        ),
        const SizedBox(height: 20),
        DTCard(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(children: [
              Expanded(
                child: Column(children: [
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    CountUpText('$streak', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
                    const SizedBox(width: 4),
                    FlameFlicker(active: streak > 0),
                  ]),
                  const SizedBox(height: 2),
                  Text('Day streak', textAlign: TextAlign.center, style: TextStyle(color: p.muted, fontSize: 12)),
                ]),
              ),
              _stat(context, '${s.habits.length}', 'Total habits'),
              _stat(context, '$rate%', 'Success rate'),
            ]),
          ),
        ),
      ],
    );
  }
}
class HabitsScreen extends StatelessWidget {
  const HabitsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final h = c.maxHeight.isFinite ? c.maxHeight : MediaQuery.of(context).size.height * 0.8;
      return SizedBox(height: h, width: double.infinity, child: const _HabitsBody());
    });
  }
}