import 'package:daytim/state/prefs.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'calendar_screen.dart';

class TodayScreen extends StatelessWidget {
  const TodayScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final p = Palette.of(context);
    final now = DateTime.now();
    final next = s.upNext;
    final cd = s.nextCountdown;
    final pct = s.habits.isEmpty ? 0 : (s.habitsDoneToday * 100 / s.habitsDueToday.length).round();
    final today = s.eventsOn(now);

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      PageHeader('Today', '${DateFormat('EEEE, d MMMM y').format(now)} · ${s.openTasks} open tasks · ${s.habitsToGo} habits to go'),
      DTCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [Icon(Icons.schedule, size: 16, color: p.muted), const SizedBox(width: 6), Text('Up next', style: TextStyle(color: p.muted))]),
          const SizedBox(height: 8),
          Text(next?.title ?? 'Nothing scheduled', style: serif(context, size: 26)),
          const SizedBox(height: 4),
          Text(next == null ? 'Add your first event for today.' : Prefs.i.timeFmt.format(next.startsAt), style: TextStyle(color: p.muted)),
        ]),
      ),
      DTCard(
        color: DT.accent,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Row(children: [Icon(Icons.local_fire_department_outlined, size: 16, color: Colors.white70), SizedBox(width: 6), Text('Habits today', style: TextStyle(color: Colors.white70))]),
          const SizedBox(height: 8),
          Text('${s.habitsDoneToday}/${s.habitsDueToday.length}', style: serif(context, size: 38).copyWith(color: Colors.white)),
          Text('$pct% complete', style: const TextStyle(color: Colors.white)),
        ]),
      ),
      DTCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [Icon(Icons.track_changes, size: 16, color: p.muted), const SizedBox(width: 6), Text('Next countdown', style: TextStyle(color: p.muted))]),
          const SizedBox(height: 8),
          Text(cd?.title ?? 'No countdowns yet', style: serif(context, size: 26)),
          if (cd != null) Text('${cd.daysLeft} days left · ${DateFormat('EEE, d MMM').format(cd.target)}', style: TextStyle(color: p.muted)),
        ]),
      ),
      DTCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Today’s schedule', style: serif(context, size: 22)),
          const SizedBox(height: 8),
          if (today.isEmpty) Text('No events today.', style: TextStyle(color: p.muted)),
          for (final e in today) EventTile(e),
        ]),
      ),
    ]);
  }
}
