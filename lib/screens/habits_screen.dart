import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/create_sheet.dart';

class HabitsScreen extends StatelessWidget {
  const HabitsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final p = Palette.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const PageHeader('Habits', 'Keep the chain going'),
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Text('${s.habitsDoneToday} done today', style: TextStyle(color: p.muted)),
        PillButton('+ New habit', () => showCreateSheet(context, initial: 2)),
      ]),
      const SizedBox(height: 16),
      if (s.habits.isEmpty) const EmptyNote('No habits yet.'),
      for (final h in s.habits)
        DTCard(
          onTap: () => showCreateSheet(context, editing: h),
          child: Row(children: [
            GestureDetector(
              onTap: () => s.toggleHabit(h),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 44, height: 44,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: s.habitDone(h.id, DateTime.now()) ? DT.accent : Colors.transparent,
                  border: Border.all(color: DT.accent, width: 2),
                ),
                child: Icon(Icons.check, color: s.habitDone(h.id, DateTime.now()) ? Colors.white : DT.accent),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(h.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                Text('🔥 ${s.streak(h.id)} day streak', style: TextStyle(color: p.muted, fontSize: 13)),
              ]),
            ),
            IconButton(icon: Icon(Icons.delete_outline, color: p.muted), onPressed: () async { if (await confirmDelete(context, 'this habit')) s.deleteHabit(h.id); }),
          ]),
        ),
    ]);
  }
}
