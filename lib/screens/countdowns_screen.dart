import 'package:daytim/widgets/motion.dart';
import 'package:daytim/widgets/motion6.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/create_sheet.dart';

class CountdownsScreen extends StatelessWidget {
  const CountdownsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final p = Palette.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const PageHeader('Countdowns', 'Important dates coming up'),
      Align(alignment: Alignment.centerRight, child: PillButton('+ New countdown', () => showCreateSheet(context, initial: 3))),
      const SizedBox(height: 16),
      if (s.countdowns.isEmpty)
        Center(
          child: Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Column(children: [
              const Floating(child: Icon(Icons.timer_outlined, size: 48, color: DT.accent)),
              const EmptyNote('No countdowns yet.'),
            ]),
          ),
        ),
      for (final c in s.countdowns)
        DTCard(
          onTap: () => showCreateSheet(context, editing: c),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text(DateFormat('EEE, d MMM').format(c.target), style: TextStyle(color: p.muted, fontSize: 13)),
              GestureDetector(onTap: () async { if (await confirmDelete(context, 'this countdown')) s.deleteCountdown(c.id); }, child: Icon(Icons.delete_outline, color: p.muted)),
            ]),
            Text(c.title, style: serif(context, size: 26)),
            if (c.note.isNotEmpty) Text(c.note, style: TextStyle(color: p.muted)),
            const SizedBox(height: 10),
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(c.passed ? 'Passed' : (c.daysLeft == 0 ? 'Today!' : '${c.daysLeft}'), style: serif(context, size: 44)),
              const SizedBox(width: 8),
              if (!c.passed && c.daysLeft > 0) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text('days left', style: TextStyle(color: p.muted))),
              if (c.repeatYearly) Padding(padding: const EdgeInsets.only(bottom: 8, left: 8), child: Icon(Icons.repeat, size: 16, color: p.muted)),
              const Spacer(),
              GlowRing(value: c.passed ? 1.0 : (1 - (c.daysLeft.clamp(0, 365) / 365)), size: 52),
            ]),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(value: c.passed ? 1 : (1 - (c.daysLeft.clamp(0, 365) / 365)), minHeight: 8, color: DT.accent, backgroundColor: p.border),
            ),
          ]),
        ),
    ]);
  }
}
