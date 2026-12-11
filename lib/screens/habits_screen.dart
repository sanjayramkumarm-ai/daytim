import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../state/prefs.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/create_sheet.dart';

class HabitsScreen extends StatelessWidget {
  const HabitsScreen({super.key});

  String _time(int m) => Prefs.i.timeFmt.format(DateTime(2000, 1, 1, m ~/ 60, m % 60));

  Widget _card(BuildContext context, AppState s, Habit h, bool scheduledToday) {
    final p = Palette.of(context);
    final today = DateTime.now();
    final done = scheduledToday && s.habitDone(h.id, today);
    final streak = s.streak(h.id);
    final sub = [
      if (h.remindTime != null) _time(h.remindTime!),
      h.repeatLabel,
      if (streak > 0) '\u{1F525} $streak',
    ].join(' \u00b7 ');
    return DTCard(
      onTap: () => showCreateSheet(context, editing: h),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(children: [
        if (scheduledToday)
          GestureDetector(
            onTap: () => s.toggleHabit(h),
            child: Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: done ? DT.accent : null,
                border: Border.all(color: done ? DT.accent : p.muted, width: 2),
                borderRadius: BorderRadius.circular(8),
              ),
              child: done ? const Icon(Icons.check, size: 20, color: Colors.white) : null,
            ),
          )
        else
          Icon(Icons.event_busy_outlined, color: p.muted),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
              h.title,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 17,
                decoration: done ? TextDecoration.lineThrough : null,
                color: scheduledToday ? null : p.muted,
              ),
            ),
            if (h.description.isNotEmpty) Text(h.description, style: TextStyle(color: p.muted, fontSize: 13)),
            const SizedBox(height: 2),
            Text(sub, style: TextStyle(color: p.muted, fontSize: 13)),
          ]),
        ),
        IconButton(
          icon: Icon(Icons.delete_outline, color: p.muted),
          onPressed: () async {
            if (await confirmDelete(context, 'this habit')) s.deleteHabit(h.id);
          },
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final p = Palette.of(context);
    final today = DateTime.now();
    final due = s.habits.where((h) => h.scheduledOn(today)).toList()
      ..sort((a, b) => (a.remindTime ?? 99999).compareTo(b.remindTime ?? 99999));
    final other = s.habits.where((h) => !h.scheduledOn(today)).toList();
    final done = due.where((h) => s.habitDone(h.id, today)).length;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 130),
      children: [
        Text('Habits', style: serif(context, size: 40)),
        const SizedBox(height: 6),
        Text('$done of ${due.length} completed today', style: TextStyle(color: p.muted, fontSize: 16)),
        const SizedBox(height: 16),
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton(
            onPressed: () => showCreateSheet(context, initial: 2),
            style: FilledButton.styleFrom(
              backgroundColor: DT.accent,
              foregroundColor: Colors.white,
              shape: const StadiumBorder(),
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
            ),
            child: const Text('+ Add Habit', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          ),
        ),
        const SizedBox(height: 16),
        if (s.habits.isEmpty)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Text('No habits yet.\nTap + Add Habit to create your first one.', textAlign: TextAlign.center, style: TextStyle(color: p.muted)),
          ),
        if (due.isNotEmpty) ...[
          Padding(padding: const EdgeInsets.only(bottom: 8), child: Text('My Habits', style: serif(context, size: 22))),
          for (final h in due) _card(context, s, h, true),
        ],
        if (other.isNotEmpty) ...[
          Padding(padding: const EdgeInsets.fromLTRB(0, 12, 0, 8), child: Text('Not scheduled today', style: TextStyle(color: p.muted, fontWeight: FontWeight.w600))),
          for (final h in other) _card(context, s, h, false),
        ],
      ],
    );
  }
}