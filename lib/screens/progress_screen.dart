import 'package:daytim/widgets/motion4.dart';
import 'package:daytim/widgets/motion.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../state/progress.dart';
import '../theme.dart';
import '../widgets/common.dart';

class ProgressScreen extends StatefulWidget {
  const ProgressScreen({super.key});
  @override
  State<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends State<ProgressScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _g = AnimationController(vsync: this, duration: const Duration(milliseconds: 500));
  @override
  void initState() {
    super.initState();
    _g.addListener(() { if (mounted) setState(() {}); });
    _g.forward();
    WidgetsBinding.instance.addPostFrameCallback((_) => Progress.i.loadMoods());
  }

  @override
  void dispose() {
    _g.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    return Scaffold(
      appBar: AppBar(title: const Text('Progress')),
      body: ListenableBuilder(
        listenable: Progress.i,
        builder: (context, _) {
          final st = Progress.stats(s);
          return ListView(padding: const EdgeInsets.all(16), children: [
            _level(context, st),
            _badges(context, st),
            _mood(context, s),
            _heatmap(context, s),
            _weekly(context, s),
          ]);
        },
      ),
    );
  }

  // ───────── level / streak / XP ─────────
  Widget _level(BuildContext context, Stats st) {
    return DTCard(
      color: DT.accent,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Text('🔥', style: TextStyle(fontSize: 36)),
          const SizedBox(width: 12),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(st.streak == 0 ? 'Start your streak today' : '${st.streak} day streak', style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
            Text('Best streak: ${st.best} days', style: const TextStyle(color: Colors.white70)),
          ]),
        ]),
        const SizedBox(height: 18),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text('Level ${st.level} · ${st.title}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16)),
          CountUpText('${st.xp} XP', style: const TextStyle(color: Colors.white)),
        ]),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: TweenAnimationBuilder<double>(tween: Tween<double>(begin: 0, end: st.progress.toDouble().clamp(0.0, 1.0).toDouble()), duration: motionReduced(context) ? Duration.zero : const Duration(milliseconds: 500), curve: Curves.easeInOut, builder: (context, v, _) => LinearProgressIndicator(value: v, minHeight: 10, backgroundColor: Colors.white24, valueColor: const AlwaysStoppedAnimation(Colors.white))),
        ),
        const SizedBox(height: 6),
        Text('${st.toNext} XP to level ${st.level + 1}', style: const TextStyle(color: Colors.white70)),
        const SizedBox(height: 10),
        const Text('Habit check-in +10 XP · Task done +20 XP · Mood log +5 XP', style: TextStyle(color: Colors.white60, fontSize: 12)),
      ]),
    );
  }

  // ───────── badges ─────────
  Widget _badges(BuildContext context, Stats st) {
    final p = Palette.of(context);
    final earned = st.badges.where((b) => b.earned).length;
    return DTCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Badges  $earned/${st.badges.length}', style: serif(context, size: 22)),
        const SizedBox(height: 12),
        Wrap(spacing: 10, runSpacing: 10, children: [
          for (final b in st.badges)
            Tooltip(
              message: b.desc,
              triggerMode: TooltipTriggerMode.tap,
              child: Container(
                width: 92,
                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
                decoration: BoxDecoration(
                  border: Border.all(color: b.earned ? DT.accent : p.border),
                  borderRadius: BorderRadius.circular(16),
                  color: b.earned ? DT.accent.withOpacity(.08) : null,
                ),
                child: Opacity(
                  opacity: b.earned ? 1 : .35,
                  child: Column(children: [
                    Text(b.emoji, style: const TextStyle(fontSize: 28)),
                    const SizedBox(height: 6),
                    Text(b.title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                  ]),
                ),
              ),
            ),
        ]),
        const SizedBox(height: 8),
        Text('Tap a badge to see how to earn it', style: TextStyle(color: p.muted, fontSize: 12)),
      ]),
    );
  }

  // ───────── mood ─────────
  Widget _mood(BuildContext context, AppState s) {
    final p = Palette.of(context);
    final today = dateOnly(DateTime.now());
    final cur = Progress.i.moods[dayKey(today)];
    return DTCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('How was your day?', style: serif(context, size: 22)),
        const SizedBox(height: 14),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          for (var i = 0; i < 5; i++)
            GestureDetector(
              onTap: () async {
                final first = cur == null;
                final err = await Progress.i.setMood(i + 1);
                if (!mounted) return;
                if (err != null) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not save mood: $err')));
                } else {
                  if (first) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Mood saved  +5 XP')));
                  Progress.checkLevel(s);
                }
              },
              child: Column(children: [
                Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: cur == i + 1 ? DT.accent.withOpacity(.15) : null,
                    border: Border.all(color: cur == i + 1 ? DT.accent : p.border, width: cur == i + 1 ? 2.5 : 1),
                  ),
                  child: Center(child: Text(Progress.moodEmoji[i], style: const TextStyle(fontSize: 28))),
                ),
                const SizedBox(height: 4),
                Text(Progress.moodLabel[i], style: TextStyle(fontSize: 11, color: p.muted)),
              ]),
            ),
        ]),
        const SizedBox(height: 16),
        Text('Last 7 days', style: TextStyle(color: p.muted)),
        const SizedBox(height: 8),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          for (var k = 6; k >= 0; k--)
            Builder(builder: (_) {
              final d = today.subtract(Duration(days: k));
              final m = Progress.i.moods[dayKey(d)];
              return Column(children: [
                Text('MTWTFSS'[d.weekday - 1], style: TextStyle(fontSize: 11, color: p.muted)),
                const SizedBox(height: 4),
                Text(m == null ? '·' : Progress.moodEmoji[m - 1], style: const TextStyle(fontSize: 22)),
              ]);
            }),
        ]),
      ]),
    );
  }

  // ───────── heatmap ─────────
  Color _heat(int n, int total, Palette p) {
    if (n <= 0) return p.border;
    final double r = total <= 0 ? 1.0 : (n / total).clamp(0.0, 1.0).toDouble();
    if (r <= .25) return const Color(0xFF9BE9A8);
    if (r <= .5) return const Color(0xFF40C463);
    if (r <= .75) return const Color(0xFF30A14E);
    return const Color(0xFF216E39);
  }

  Widget _heatmap(BuildContext context, AppState s) {
    final p = Palette.of(context);
    final by = s.logCountByDay;
    final total = s.habits.length;
    const cell = 13.0, gap = 3.0;
    return DTCard(
      child: LayoutBuilder(builder: (context, c) {
        final weeks = ((c.maxWidth + gap) / (cell + gap)).floor().clamp(4, 40);
        final today = dateOnly(DateTime.now());
        final monday = today.subtract(Duration(days: today.weekday - 1));
        final start = monday.subtract(Duration(days: 7 * (weeks - 1)));
        var checkins = 0;
        final cols = <Widget>[];
        for (var w = 0; w < weeks; w++) {
          final cells = <Widget>[];
          for (var d = 0; d < 7; d++) {
            final day = start.add(Duration(days: w * 7 + d));
            if (day.isAfter(today)) {
              cells.add(const SizedBox(width: cell, height: cell + gap));
              continue;
            }
            final n = by[dayKey(day)] ?? 0;
            checkins += n;
            cells.add(Container(
              width: cell,
              height: cell,
              margin: const EdgeInsets.only(bottom: gap),
              decoration: BoxDecoration(color: _heat(n, total, p), borderRadius: BorderRadius.circular(3)),
            ));
          }
          cols.add(Padding(padding: EdgeInsets.only(right: w == weeks - 1 ? 0 : gap), child: Column(children: cells)));
        }
        Widget sq(Color col) => Container(width: 11, height: 11, margin: const EdgeInsets.symmetric(horizontal: 2), decoration: BoxDecoration(color: col, borderRadius: BorderRadius.circular(2)));
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Habit heatmap', style: serif(context, size: 22)),
          const SizedBox(height: 2),
          Text('$checkins check-ins in the last $weeks weeks', style: TextStyle(color: p.muted)),
          const SizedBox(height: 12),
          Row(children: cols),
          const SizedBox(height: 10),
          Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            Text('Less', style: TextStyle(fontSize: 11, color: p.muted)),
            const SizedBox(width: 4),
            sq(p.border),
            sq(const Color(0xFF9BE9A8)),
            sq(const Color(0xFF40C463)),
            sq(const Color(0xFF30A14E)),
            sq(const Color(0xFF216E39)),
            const SizedBox(width: 4),
            Text('More', style: TextStyle(fontSize: 11, color: p.muted)),
          ]),
        ]);
      }),
    );
  }

  // ───────── weekly report ─────────
  Widget _stat(BuildContext c, String big, String label) {
    final p = Palette.of(c);
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
        decoration: BoxDecoration(border: Border.all(color: p.border), borderRadius: BorderRadius.circular(16)),
        child: Column(children: [
          Text(big, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(label, textAlign: TextAlign.center, style: TextStyle(color: p.muted, fontSize: 12)),
        ]),
      ),
    );
  }

  Widget _weekly(BuildContext context, AppState s) {
    final p = Palette.of(context);
    final today = dateOnly(DateTime.now());
    final monday = today.subtract(Duration(days: today.weekday - 1));
    final sunday = monday.add(const Duration(days: 6));
    final by = s.logCountByDay;
    final hc = s.habits.length;
    int doneOn(DateTime d) => math.min(by[dayKey(d)] ?? 0, hc);

    final elapsed = today.weekday;
    var thisDone = 0, lastDone = 0;
    for (var i = 0; i < elapsed; i++) {
      thisDone += doneOn(monday.add(Duration(days: i)));
    }
    for (var i = 0; i < 7; i++) {
      lastDone += doneOn(monday.subtract(Duration(days: 7 - i)));
    }
    final thisPct = hc == 0 ? 0 : (thisDone * 100 / (hc * elapsed)).round();
    final lastPct = hc == 0 ? 0 : (lastDone * 100 / (hc * 7)).round();
    final diff = thisPct - lastPct;

    final due = s.tasks.where((t) => t.due != null && !dateOnly(t.due!).isBefore(monday) && !dateOnly(t.due!).isAfter(sunday)).toList();
    final dueDone = due.where((t) => t.done).length;
    final taskPct = due.isEmpty ? 0 : (dueDone * 100 / due.length).round();

    var events = 0;
    for (var i = 0; i < 7; i++) {
      events += s.eventsOn(monday.add(Duration(days: i))).length;
    }
    final moodVals = <int>[for (var i = 0; i < 7; i++) if (Progress.i.moods[dayKey(monday.add(Duration(days: i)))] != null) Progress.i.moods[dayKey(monday.add(Duration(days: i)))]!];
    final moodAvg = moodVals.isEmpty ? null : moodVals.reduce((a, b) => a + b) / moodVals.length;

    final fmt = DateFormat('d MMM');
    return DTCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Weekly report', style: serif(context, size: 22)),
        const SizedBox(height: 2),
        Text('${fmt.format(monday)} – ${fmt.format(sunday)}', style: TextStyle(color: p.muted)),
        const SizedBox(height: 14),
        Row(children: [
          _stat(context, '$thisPct%', 'habits done'),
          _stat(context, due.isEmpty ? '–' : '$taskPct%', due.isEmpty ? 'no tasks due' : 'tasks due done ($dueDone/${due.length})'),
          _stat(context, '$events', 'events'),
        ]),
        const SizedBox(height: 10),
        Text(
          hc == 0
              ? 'Add a habit to see your weekly completion.'
              : diff > 0
                  ? '▲ +$diff% habit completion vs last week'
                  : diff < 0
                      ? '▼ $diff% habit completion vs last week'
                      : 'Same habit completion as last week ($lastPct%)',
          style: TextStyle(color: diff > 0 ? Colors.green : (diff < 0 ? Colors.redAccent : p.muted), fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 16),
        Text('Habits completed per day', style: TextStyle(color: p.muted)),
        const SizedBox(height: 8),
        SizedBox(
          height: 150,
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (var i = 0; i < 7; i++)
              Expanded(
                child: Builder(builder: (_) {
                  final d = monday.add(Duration(days: i));
                  final future = d.isAfter(today);
                  final n = doneOn(d);
                  final h = hc == 0 ? 4.0 : 4 + 90.0 * n / hc;
                  return Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                    Text(future ? '' : '$n', style: const TextStyle(fontSize: 12)),
                    const SizedBox(height: 4),
                    Container(
                      height: 4 + (h - 4) * (motionReduced(context) ? 1.0 : Curves.easeOutCubic.transform(_g.value)),
                      margin: const EdgeInsets.symmetric(horizontal: 6),
                      decoration: BoxDecoration(
                        color: future ? p.border.withOpacity(.5) : (d == today ? DT.accent : DT.accent.withOpacity(.55)),
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text('MTWTFSS'[i], style: TextStyle(color: d == today ? DT.accent : p.muted, fontWeight: d == today ? FontWeight.w800 : FontWeight.w500)),
                  ]);
                }),
              ),
          ]),
        ),
        const SizedBox(height: 14),
        Text(
          moodAvg == null ? 'Mood this week: no entries yet' : 'Mood this week: ${Progress.moodEmoji[moodAvg.round() - 1]}  ${moodAvg.toStringAsFixed(1)} / 5',
          style: TextStyle(color: p.muted),
        ),
      ]),
    );
  }
}