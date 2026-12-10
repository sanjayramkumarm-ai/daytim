import 'package:daytim/state/prefs.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/create_sheet.dart';

class TasksScreen extends StatefulWidget {
  const TasksScreen({super.key});
  @override
  State<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends State<TasksScreen> {
  String _filter = 'All';

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final p = Palette.of(context);
    final list = s.tasks.where((t) => _filter == 'All' || (_filter == 'Open' ? !t.done : t.done)).toList();
    Color pc(String x) => x == 'high' ? Colors.redAccent : x == 'medium' ? DT.amber : DT.teal;

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      PageHeader('Tasks', '${s.openTasks} open tasks · ${s.habitsToGo} habits to go'),
      Row(children: [
        for (final f in ['All', 'Open', 'Done'])
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(f),
              selected: _filter == f,
              onSelected: (_) => setState(() => _filter = f),
              selectedColor: DT.accent.withValues(alpha: .2),
              shape: const StadiumBorder(),
              showCheckmark: false,
            ),
          ),
        const Spacer(),
        PillButton('+ New task', () => showCreateSheet(context, initial: 1)),
      ]),
      const SizedBox(height: 16),
      if (list.isEmpty) const EmptyNote('No tasks here.'),
      for (final t in list)
        DTCard(
          onTap: () => showCreateSheet(context, editing: t),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Row(children: [
            Checkbox(value: t.done, activeColor: DT.accent, onChanged: (_) => s.toggleTask(t)),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t.title, style: TextStyle(fontWeight: FontWeight.w600, decoration: t.done ? TextDecoration.lineThrough : null, color: t.done ? p.muted : p.text)),
                Row(children: [
                  Container(width: 8, height: 8, decoration: BoxDecoration(shape: BoxShape.circle, color: pc(t.priority))),
                  const SizedBox(width: 6),
                  Text(t.priority + (t.due == null ? '' : ' · due ${DateFormat('d MMM').format(t.due!)}${t.dueMinutes == null ? '' : ' ' + Prefs.i.timeFmt.format(DateTime(2000, 1, 1, t.dueMinutes! ~/ 60, t.dueMinutes! % 60))}') + (t.overdue ? ' · overdue' : ''), style: TextStyle(color: t.overdue ? Colors.redAccent : p.muted, fontSize: 12)),
                ]),
              ]),
            ),
            IconButton(icon: Icon(Icons.delete_outline, color: p.muted), onPressed: () async { if (await confirmDelete(context, 'this task')) s.deleteTask(t.id); }),
          ]),
        ),
    ]);
  }
}
