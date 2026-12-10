import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';

class InsightsScreen extends StatelessWidget {
  const InsightsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final p = Palette.of(context);
    final levels = ['high', 'medium', 'low'];
    int count(String lv, bool done) => s.tasks.where((t) => t.priority == lv && t.done == done).length;
    final maxV = levels.map((l) => count(l, true) + count(l, false)).fold<int>(0, (a, b) => a > b ? a : b);
    final pct = s.habits.isEmpty ? 0 : (s.habitsDoneToday * 100 / s.habits.length).round();
    final now = DateTime.now();
    final monthEvents = s.events.where((e) => e.startsAt.year == now.year && e.startsAt.month == now.month).length;

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      PageHeader('Insights', DateFormat('EEEE, d MMMM y').format(now)),
      DTCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Tasks by priority', style: serif(context, size: 22)),
          const SizedBox(height: 4),
          Text('${s.tasks.where((t) => t.done).length} done · ${s.openTasks} open', style: TextStyle(color: p.muted)),
          const SizedBox(height: 16),
          if (maxV == 0)
            Text('No tasks yet - add one to see your chart.', style: TextStyle(color: p.muted))
          else
            SizedBox(
              height: 160,
              child: Row(crossAxisAlignment: CrossAxisAlignment.end, mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
                for (final l in levels)
                  Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                    Text('${count(l, true)}/${count(l, true) + count(l, false)}', style: TextStyle(color: p.muted, fontSize: 12)),
                    const SizedBox(height: 4),
                    Container(width: 36, height: 110.0 * count(l, false) / maxV, color: DT.accent),
                    Container(width: 36, height: 110.0 * count(l, true) / maxV, color: DT.teal),
                    const SizedBox(height: 6),
                    Text(l, style: TextStyle(color: p.muted, fontSize: 12)),
                  ]),
              ]),
            ),
          const SizedBox(height: 10),
          Row(children: [
            Container(width: 10, height: 10, color: DT.teal), const SizedBox(width: 6), Text('done', style: TextStyle(color: p.muted, fontSize: 12)),
            const SizedBox(width: 14),
            Container(width: 10, height: 10, color: DT.accent), const SizedBox(width: 6), Text('open', style: TextStyle(color: p.muted, fontSize: 12)),
          ]),
        ]),
      ),
      DTCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Habit momentum', style: serif(context, size: 22)),
          const SizedBox(height: 10),
          Row(children: [
            Text('$pct%', style: serif(context, size: 48)),
            const SizedBox(width: 14),
            Expanded(child: Text('Habits done today\n${s.habitsDoneToday} of ${s.habits.length}', style: TextStyle(color: p.muted))),
          ]),
        ]),
      ),
      DTCard(
        child: Row(children: [
          Expanded(child: Text('Events this month', style: serif(context, size: 22))),
          Text('$monthEvents', style: serif(context, size: 36)),
        ]),
      ),
    ]);
  }
}
