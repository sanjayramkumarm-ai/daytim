import 'package:daytim/widgets/motion4.dart';
import 'package:daytim/widgets/motion.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../state/habit_stats.dart';
import '../state/progress.dart';
import '../theme.dart';
import '../widgets/common.dart';

const _weekdays = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];

class _R {
  final int done, total;
  const _R(this.done, this.total);
  _R operator +(_R o) => _R(done + o.done, total + o.total);
  int? get pct => total == 0 ? null : (done * 100 / total).round();
}

/// All numbers on this page come from here, calculated from the real app data.
class _Data {
  final AppState s;
  final DateTime today;
  final Map<String, DateTime> firstDone = {};
  _Data(this.s) : today = dateOnly(DateTime.now()) {
    for (final h in s.habits) {
      for (var i = 400; i >= 0; i--) {
        final d = today.subtract(Duration(days: i));
        if (s.habitDone(h.id, d)) {
          firstDone[h.id] = d;
          break;
        }
      }
    }
  }

  DateTime get monday => today.subtract(Duration(days: today.weekday - 1));
  DateTime next(DateTime d) => DateTime(d.year, d.month, d.day + 1);

  /// A habit counts on a day if it was scheduled, not paused, and you had started it.
  bool counted(Habit h, DateTime d) {
    if (h.paused || !h.scheduledOn(d)) return false;
    final f = firstDone[h.id];
    if (f == null) return sameDay(d, today);
    return !d.isBefore(f);
  }

  _R habitDay(DateTime d) {
    var done = 0, total = 0;
    for (final h in s.habits) {
      if (counted(h, d)) {
        total++;
        if (s.habitDone(h.id, d)) done++;
      }
    }
    return _R(done, total);
  }

  _R taskDay(DateTime d) {
    var done = 0, total = 0;
    for (final t in s.tasks) {
      if (t.due != null && sameDay(t.due!, d)) {
        total++;
        if (t.done) done++;
      }
    }
    return _R(done, total);
  }

  _R span(DateTime a, DateTime b, {bool habits = true, bool tasks = true}) {
    var r = const _R(0, 0);
    var d = a;
    while (!d.isAfter(b) && !d.isAfter(today)) {
      if (habits) r = r + habitDay(d);
      if (tasks) r = r + taskDay(d);
      d = next(d);
    }
    return r;
  }

  double? mood(DateTime a, DateTime b) {
    final v = <int>[];
    var d = a;
    while (!d.isAfter(b)) {
      final m = Progress.i.moods[dayKey(d)];
      if (m != null) v.add(m);
      d = next(d);
    }
    return v.isEmpty ? null : v.reduce((x, y) => x + y) / v.length;
  }

  int events(DateTime a, DateTime b) {
    var n = 0;
    var d = a;
    while (!d.isAfter(b)) {
      n += s.eventsOn(d).length;
      d = next(d);
    }
    return n;
  }

  int get overdue => s.tasks.where((t) => !t.done && t.due != null && dateOnly(t.due!).isBefore(today)).length;
  int get completed => s.tasks.where((t) => t.done).length;
  int get pending => s.tasks.length - completed - overdue;
}

class InsightsScreen extends StatelessWidget {
  const InsightsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final h = c.maxHeight.isFinite ? c.maxHeight : MediaQuery.of(context).size.height * 0.8;
      return SizedBox(height: h, width: double.infinity, child: const _InsightsBody());
    });
  }
}

class _InsightsBody extends StatelessWidget {
  const _InsightsBody();

  Widget _card(BuildContext context, String title, String? sub, Widget child) {
    final p = Palette.of(context);
    return DTCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: serif(context, size: 22)),
        if (sub != null) Padding(padding: const EdgeInsets.only(top: 2), child: Text(sub, style: TextStyle(color: p.muted, fontSize: 13))),
        const SizedBox(height: 14),
        child,
      ]),
    );
  }

  Widget _tile(BuildContext context, String big, String label, [String? sub]) {
    final p = Palette.of(context);
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
        decoration: BoxDecoration(border: Border.all(color: p.border), borderRadius: BorderRadius.circular(16)),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          CountUpText(big, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
          const SizedBox(height: 2),
          Text(label, textAlign: TextAlign.center, style: TextStyle(color: p.muted, fontSize: 12)),
          if (sub != null) Text(sub, textAlign: TextAlign.center, style: TextStyle(color: DT.accent, fontSize: 11, fontWeight: FontWeight.w600)),
        ]),
      ),
    );
  }

  Widget _bars(BuildContext context, List<String> labels, List<int?> vals, int highlight) {
    final p = Palette.of(context);
    return SizedBox(
      height: 132,
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        for (var i = 0; i < vals.length; i++)
          Expanded(
            child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
              Text(vals[i] == null ? '\u2013' : '${vals[i]}%', style: const TextStyle(fontSize: 11)),
              const SizedBox(height: 4),
              TweenAnimationBuilder<double>(tween: Tween<double>(begin: 0, end: 1), duration: motionReduced(context) ? Duration.zero : const Duration(milliseconds: 500), curve: Curves.easeOutCubic, builder: (context, g, _) => Container(height: 4 + 80.0 * ((vals[i] ?? 0) / 100) * g,
                margin: const EdgeInsets.symmetric(horizontal: 5),
                decoration: BoxDecoration(
                  color: vals[i] == null ? p.border : (i == highlight ? DT.accent : DT.accent.withOpacity(.55)),
                  borderRadius: BorderRadius.circular(6),
                ),
              )),
              const SizedBox(height: 4),
              Text(labels[i], style: TextStyle(fontSize: 11, color: i == highlight ? DT.accent : p.muted, fontWeight: i == highlight ? FontWeight.w800 : FontWeight.w500)),
            ]),
          ),
      ]),
    );
  }

  Widget _meter(BuildContext context, double v, {Color? color}) {
    final p = Palette.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: TweenAnimationBuilder<double>(tween: Tween<double>(begin: 0, end: v.clamp(0.0, 1.0).toDouble()), duration: motionReduced(context) ? Duration.zero : const Duration(milliseconds: 500), curve: Curves.easeInOut, builder: (context, x, _) => LinearProgressIndicator(value: x, minHeight: 8, backgroundColor: p.border, valueColor: AlwaysStoppedAnimation(color ?? DT.accent))),
    );
  }

  // 1 ─ overview
  Widget _overview(BuildContext context, AppState s, _Data d) {
    return _card(context, 'Overview', 'Everything you have in DayTim', IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _tile(context, '${s.tasks.length}', 'Tasks', '${d.completed} done'),
      _tile(context, '${s.events.length}', 'Events'),
      _tile(context, '${s.habits.length}', 'Habits', '${s.habits.where((h) => h.paused).length} paused'),
    ])));
  }

  // 2 ─ productivity
  Widget _productivity(BuildContext context, AppState s, _Data d) {
    final p = Palette.of(context);
    final days = [for (var i = 6; i >= 0; i--) d.today.subtract(Duration(days: i))];
    final dayVals = [for (final x in days) d.span(x, x).pct];
    final dayLabels = [for (final x in days) 'MTWTFSS'[x.weekday - 1]];
    final weekVals = <int?>[];
    final weekLabels = <String>[];
    for (var k = 3; k >= 0; k--) {
      final mon = d.monday.subtract(Duration(days: 7 * k));
      weekVals.add(d.span(mon, mon.add(const Duration(days: 6))).pct);
      weekLabels.add(DateFormat('d MMM').format(mon));
    }
    return _card(
      context,
      'Productivity',
      'Habit check-ins and tasks due, as % done',
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Daily (last 7 days)', style: TextStyle(color: p.muted)),
        const SizedBox(height: 8),
        _bars(context, dayLabels, dayVals, 6),
        const SizedBox(height: 18),
        Text('Weekly (last 4 weeks)', style: TextStyle(color: p.muted)),
        const SizedBox(height: 8),
        _bars(context, weekLabels, weekVals, 3),
      ]),
    );
  }

  // 3 ─ habit analytics
  Widget _habitAnalytics(BuildContext context, AppState s, _Data d) {
    final p = Palette.of(context);
    final active = s.habits.where((h) => !h.paused).toList();
    if (active.isEmpty) {
      return _card(context, 'Habit analytics', null, Text('Add a habit to see its completion rate.', style: TextStyle(color: p.muted)));
    }
    final stats = {for (final h in active) h.id: habitStat(s, h)};
    active.sort((a, b) => stats[b.id]!.rate.compareTo(stats[a.id]!.rate));
    var done = 0, sched = 0;
    for (final st in stats.values) {
      done += st.done30;
      sched += st.scheduled30;
    }
    final overall = sched == 0 ? 0 : (done * 100 / sched).round();
    return _card(
      context,
      'Habit analytics',
      'Last 30 days \u00b7 overall $overall%',
      Column(children: [
        for (final h in active)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(h.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700))),
                Text('${stats[h.id]!.rate}%', style: const TextStyle(fontWeight: FontWeight.w800)),
              ]),
              const SizedBox(height: 6),
              _meter(context, stats[h.id]!.rate / 100),
              const SizedBox(height: 4),
              Text('${stats[h.id]!.done30} of ${stats[h.id]!.scheduled30} days \u00b7 streak ${stats[h.id]!.streak}', style: TextStyle(color: p.muted, fontSize: 12)),
            ]),
          ),
      ]),
    );
  }

  // 4 ─ task analytics
  Widget _taskAnalytics(BuildContext context, AppState s, _Data d) {
    final p = Palette.of(context);
    final total = s.tasks.length;
    if (total == 0) {
      return _card(context, 'Task analytics', null, Text('Add a task to see completed, pending and overdue counts.', style: TextStyle(color: p.muted)));
    }
    final segs = <MapEntry<int, Color>>[
      MapEntry(d.completed, Colors.green),
      MapEntry(d.pending, Colors.amber),
      MapEntry(d.overdue, Colors.redAccent),
    ];
    return _card(
      context,
      'Task analytics',
      '${(d.completed * 100 / total).round()}% of all tasks completed',
      Column(children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: SizedBox(
            height: 14,
            child: Row(children: [
              for (final e in segs)
                if (e.key > 0) Expanded(flex: e.key, child: Container(color: e.value)),
            ]),
          ),
        ),
        const SizedBox(height: 14),
        Row(children: [
          _tile(context, '${d.completed}', 'Completed'),
          _tile(context, '${d.pending}', 'Pending'),
          _tile(context, '${d.overdue}', 'Overdue'),
        ]),
      ]),
    );
  }

  // 5 ─ time analytics
  Widget _timeAnalytics(BuildContext context, AppState s, _Data d) {
    final p = Palette.of(context);
    final buckets = {'Morning': 0, 'Afternoon': 0, 'Evening': 0, 'Night': 0};
    for (final e in s.events) {
      final h = e.startsAt.hour;
      final k = h >= 5 && h < 12 ? 'Morning' : (h >= 12 && h < 17 ? 'Afternoon' : (h >= 17 && h < 21 ? 'Evening' : 'Night'));
      buckets[k] = buckets[k]! + 1;
    }
    final maxB = buckets.values.fold<int>(0, math.max);
    final perDay = List<int>.filled(7, 0);
    for (var i = 0; i < 28; i++) {
      final x = d.today.subtract(Duration(days: i));
      perDay[x.weekday - 1] += s.eventsOn(x).length;
    }
    final maxD = perDay.fold<int>(0, math.max);
    return _card(
      context,
      'Time analytics',
      'When your events are scheduled',
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (s.events.isEmpty) Text('Add events to see which part of the day is busiest.', style: TextStyle(color: p.muted)),
        if (s.events.isNotEmpty)
          for (final e in buckets.entries)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(children: [
                SizedBox(width: 84, child: Text(e.key)),
                Expanded(child: _meter(context, maxB == 0 ? 0 : e.value / maxB)),
                SizedBox(width: 34, child: Text('${e.value}', textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w700))),
              ]),
            ),
        if (maxD > 0) ...[
          const SizedBox(height: 6),
          Text('Busiest weekday (last 4 weeks): ${_weekdays[perDay.indexOf(maxD)]} with $maxD events', style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
        const SizedBox(height: 8),
        Text('DayTim does not track time spent, so this shows when events are scheduled.', style: TextStyle(color: p.muted, fontSize: 12)),
      ]),
    );
  }

  // 6 ─ streaks
  Widget _streaks(BuildContext context, AppState s, _Data d) {
    final p = Palette.of(context);
    final st = Progress.stats(s);
    final list = s.habits.where((h) => !h.paused).toList()..sort((a, b) => s.streak(b.id).compareTo(s.streak(a.id)));
    return _card(
      context,
      'Streak tracking',
      'Consecutive days with a habit check-in',
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          _tile(context, '${st.streak}', 'Current streak \u{1F525}'),
          _tile(context, '${st.best}', 'Best streak'),
        ]),
        if (list.isNotEmpty) const SizedBox(height: 14),
        for (final h in list.take(3))
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(children: [
              Expanded(child: Text(h.title, maxLines: 1, overflow: TextOverflow.ellipsis)),
              Text('${s.streak(h.id)} days', style: TextStyle(color: p.muted, fontWeight: FontWeight.w600)),
            ]),
          ),
      ]),
    );
  }

  // 7 ─ heatmap
  Widget _heatmap(BuildContext context, AppState s, _Data d) {
    final p = Palette.of(context);
    final by = s.logCountByDay;
    const weeks = 14;
    final start = d.monday.subtract(const Duration(days: 7 * (weeks - 1)));
    int act(DateTime x) => (by[dayKey(x)] ?? 0) + s.eventsOn(x).length;
    Color col(int n) {
      if (n <= 0) return p.border;
      if (n == 1) return const Color(0xFF9BE9A8);
      if (n == 2) return const Color(0xFF40C463);
      if (n <= 4) return const Color(0xFF30A14E);
      return const Color(0xFF216E39);
    }

    var activeDays = 0;
    final cols = <Widget>[];
    return _card(
      context,
      'Activity heatmap',
      'Check-ins and events per day, last $weeks weeks',
      LayoutBuilder(builder: (context, c) {
        final gap = 3.0;
        var activeDays = 0;
        final cols = <Widget>[];
        final cell = ((c.maxWidth - gap * (weeks - 1)) / weeks).floorToDouble().clamp(8.0, 20.0);
        for (var w = 0; w < weeks; w++) {
          final cells = <Widget>[];
          for (var i = 0; i < 7; i++) {
            final day = start.add(Duration(days: w * 7 + i));
            if (day.isAfter(d.today)) {
              cells.add(SizedBox(width: cell, height: cell + gap));
              continue;
            }
            final n = act(day);
            if (n > 0) activeDays++;
            cells.add(Container(width: cell, height: cell, margin: EdgeInsets.only(bottom: gap), decoration: BoxDecoration(color: col(n), borderRadius: BorderRadius.circular(3))));
          }
          cols.add(Column(children: cells));
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: cols),
          const SizedBox(height: 8),
          Text('$activeDays active days', style: TextStyle(color: p.muted, fontSize: 12)),
        ]);
      }),
    );
  }

  // 8 ─ suggestions (rules applied to real data)
  List<String> _suggestions(AppState s, _Data d) {
    final out = <String>[];
    final thisH = d.span(d.monday, d.today, tasks: false);
    final lastMon = d.monday.subtract(const Duration(days: 7));
    final lastH = d.span(lastMon, lastMon.add(const Duration(days: 6)), tasks: false);
    if (thisH.pct != null) {
      out.add('You completed ${thisH.pct}% of your habits this week (${thisH.done} of ${thisH.total}).');
      if (lastH.pct != null) {
        final diff = thisH.pct! - lastH.pct!;
        if (diff > 0) out.add('Your habit completion is up $diff points compared with last week.');
        if (diff < 0) out.add('Your habit completion is down ${-diff} points compared with last week. A smaller daily goal can help you recover.');
      }
    }
    final missed = <MapEntry<String, int>>[];
    for (final h in s.habits) {
      var n = 0;
      for (var i = 1; i <= 7; i++) {
        final x = d.today.subtract(Duration(days: i));
        if (d.counted(h, x) && !s.habitDone(h.id, x)) n++;
      }
      if (n >= 2) missed.add(MapEntry(h.title, n));
    }
    missed.sort((a, b) => b.value.compareTo(a.value));
    for (final m in missed.take(2)) {
      out.add('You missed "${m.key}" ${m.value} times in the last 7 days.');
    }
    final perDay = List<int>.filled(7, 0);
    for (var i = 0; i < 56; i++) {
      final x = d.today.subtract(Duration(days: i));
      perDay[x.weekday - 1] += d.habitDay(x).done;
    }
    final best = perDay.fold<int>(0, math.max);
    if (best >= 3) out.add('Your most productive day is ${_weekdays[perDay.indexOf(best)]}, with $best habit check-ins in the last 8 weeks.');
    final tThis = d.span(d.monday, d.today, habits: false);
    final tLast = d.span(lastMon, lastMon.add(const Duration(days: 6)), habits: false);
    if (tThis.pct != null && tLast.pct != null) {
      final diff = tThis.pct! - tLast.pct!;
      if (diff > 0) out.add('You improved your task completion by $diff points (${tThis.pct}% vs ${tLast.pct}% last week).');
      if (diff < 0) out.add('Your task completion dropped ${-diff} points (${tThis.pct}% vs ${tLast.pct}% last week).');
    }
    if (d.overdue > 0) out.add('You have ${d.overdue} overdue ${d.overdue == 1 ? 'task' : 'tasks'}. Finish or reschedule them to clear your list.');
    final st = Progress.stats(s);
    if (st.streak >= 3) out.add('You are on a ${st.streak}-day streak. Keep it going!');
    if (st.streak == 0 && st.best > 0) out.add('Your best streak was ${st.best} days. Check in one habit today to start a new one.');
    final mood = d.mood(d.monday, d.today);
    if (mood != null) out.add('Your average mood this week is ${mood.toStringAsFixed(1)} out of 5.');
    if (out.isEmpty) out.add('Add a habit or a task and DAYTIM will start giving suggestions from your real data.');
    return out;
  }

  Widget _suggestionsCard(BuildContext context, AppState s, _Data d) {
    final list = _suggestions(s, d);
    return _card(
      context,
      'DAYTIM suggestions',
      'Based only on your recorded data',
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final t in list)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('\u{1F4A1}  ', style: TextStyle(fontSize: 16)),
              Expanded(child: Text(t, style: const TextStyle(fontSize: 15, height: 1.3))),
            ]),
          ),
      ]),
    );
  }

  // 9 ─ monthly report
  Widget _monthly(BuildContext context, AppState s, _Data d) {
    final p = Palette.of(context);
    final n = d.today.day;
    final thisStart = DateTime(d.today.year, d.today.month, 1);
    final lastStart = DateTime(d.today.year, d.today.month - 1, 1);
    final lastLen = DateTime(d.today.year, d.today.month, 0).day;
    final lastEnd = DateTime(lastStart.year, lastStart.month, math.min(n, lastLen));
    final hT = d.span(thisStart, d.today, tasks: false);
    final hL = d.span(lastStart, lastEnd, tasks: false);
    final tT = d.span(thisStart, d.today, habits: false);
    final tL = d.span(lastStart, lastEnd, habits: false);
    final eT = d.events(thisStart, d.today);
    final eL = d.events(lastStart, lastEnd);
    final mT = d.mood(thisStart, d.today);
    final mL = d.mood(lastStart, lastEnd);

    Widget row(String label, String a, String b, String delta, double sign) {
      final c = sign > 0 ? Colors.green : (sign < 0 ? Colors.redAccent : p.muted);
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(children: [
          Expanded(flex: 4, child: Text(label)),
          Expanded(flex: 2, child: Text(a, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700))),
          Expanded(flex: 2, child: Text(b, textAlign: TextAlign.center, style: TextStyle(color: p.muted))),
          Expanded(flex: 2, child: Text(delta, textAlign: TextAlign.right, style: TextStyle(color: c, fontWeight: FontWeight.w700))),
        ]),
      );
    }

    String sgn(num v) => v > 0 ? '+$v' : '$v';
    Widget pctRow(String label, _R a, _R b) {
      if (a.pct == null || b.pct == null) return row(label, a.pct == null ? '\u2013' : '${a.pct}%', b.pct == null ? '\u2013' : '${b.pct}%', '\u2013', 0);
      final diff = a.pct! - b.pct!;
      return row(label, '${a.pct}%', '${b.pct}%', '${sgn(diff)}%', diff.toDouble());
    }

    final head = TextStyle(color: p.muted, fontSize: 12, fontWeight: FontWeight.w600);
    return _card(
      context,
      'Monthly report',
      '${DateFormat('MMMM').format(thisStart)} (1\u2013$n) vs ${DateFormat('MMMM').format(lastStart)} (1\u2013${lastEnd.day})',
      Column(children: [
        Row(children: [
          const Expanded(flex: 4, child: SizedBox()),
          Expanded(flex: 2, child: Text('This', textAlign: TextAlign.center, style: head)),
          Expanded(flex: 2, child: Text('Last', textAlign: TextAlign.center, style: head)),
          Expanded(flex: 2, child: Text('Change', textAlign: TextAlign.right, style: head)),
        ]),
        Divider(color: p.border),
        row('Habit check-ins', '${hT.done}', '${hL.done}', sgn(hT.done - hL.done), (hT.done - hL.done).toDouble()),
        pctRow('Habit completion', hT, hL),
        pctRow('Tasks done (due)', tT, tL),
        row('Events', '$eT', '$eL', sgn(eT - eL), (eT - eL).toDouble()),
        if (mT != null && mL != null)
          row('Average mood', mT.toStringAsFixed(1), mL.toStringAsFixed(1), sgn(double.parse((mT - mL).toStringAsFixed(1))), mT - mL)
        else
          row('Average mood', mT == null ? '\u2013' : mT.toStringAsFixed(1), mL == null ? '\u2013' : mL.toStringAsFixed(1), '\u2013', 0),
      ]),
    );
  }

  // 10 ─ achievements
  Widget _achievements(BuildContext context, AppState s) {
    final p = Palette.of(context);
    final st = Progress.stats(s);
    BadgeInfo? next;
    for (final b in st.badges) {
      if (!b.earned) {
        next = b;
        break;
      }
    }
    final earned = st.badges.where((b) => b.earned).length;
    return _card(
      context,
      'Achievements',
      'Level ${st.level} \u00b7 ${st.title} \u00b7 ${st.xp} XP \u00b7 $earned/${st.badges.length} badges',
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _meter(context, st.progress),
        const SizedBox(height: 4),
        Text('${st.toNext} XP to level ${st.level + 1}', style: TextStyle(color: p.muted, fontSize: 12)),
        const SizedBox(height: 14),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final b in st.badges)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                border: Border.all(color: b.earned ? DT.accent : p.border),
                borderRadius: BorderRadius.circular(20),
                color: b.earned ? DT.accent.withOpacity(.08) : null,
              ),
              child: Opacity(opacity: b.earned ? 1 : .4, child: Text('${b.emoji} ${b.title}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600))),
            ),
        ]),
        if (next != null) ...[
          const SizedBox(height: 12),
          Text('Next goal: ${next.title} \u2013 ${next.desc}', style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final p = Palette.of(context);
    return ListenableBuilder(
      listenable: Progress.i,
      builder: (context, _) {
        final d = _Data(s);
        return ListView(
          padding: const EdgeInsets.fromLTRB(0, 4, 0, 130),
          children: [
            Text('Insights', style: serif(context, size: 32)),
            Text('Your progress, from your real data', style: TextStyle(color: p.muted)),
            const SizedBox(height: 14),
            _overview(context, s, d),
            _productivity(context, s, d),
            _habitAnalytics(context, s, d),
            _taskAnalytics(context, s, d),
            _timeAnalytics(context, s, d),
            _streaks(context, s, d),
            _heatmap(context, s, d),
            _suggestionsCard(context, s, d),
            _monthly(context, s, d),
            _achievements(context, s),
          ],
        );
      },
    );
  }
}