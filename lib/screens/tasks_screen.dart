import 'package:daytim/widgets/character.dart';
import 'package:daytim/state/prefs.dart';
import 'package:daytim/widgets/motion.dart';
import 'package:daytim/widgets/motion2.dart';
import 'package:daytim/widgets/motion3.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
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
  final Set<Object> _removing = {};
  bool _dragging = false;

  Future<void> _setPriority(AppState s, TaskItem t, String level) async {
    HapticFeedback.mediumImpact();
    await s.updateTask(t.id, t.title, level, t.due, t.dueMinutes, t.voiceMode, t.voiceMode == 'rec' ? t.voiceFile : null);
    if (mounted) showToast(context, 'Priority set to $level', icon: Icons.flag_outlined);
  }

  Widget _zone(AppState s, String level, String label, Color c) {
    return Expanded(
      child: DragTarget<TaskItem>(
        onWillAcceptWithDetails: (d) => d.data.priority != level,
        onAcceptWithDetails: (d) => _setPriority(s, d.data, level),
        builder: (context, cand, rej) {
          final hot = cand.isNotEmpty;
          return AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeInOut,
            margin: const EdgeInsets.symmetric(horizontal: 4),
            padding: const EdgeInsets.symmetric(vertical: 14),
            decoration: BoxDecoration(
              color: c.withValues(alpha: hot ? 0.35 : 0.12),
              border: Border.all(color: c, width: hot ? 2 : 1),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Center(child: Text(label, style: TextStyle(color: c, fontWeight: FontWeight.w700))),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final p = Palette.of(context);
    final list = s.tasks.where((t) => _filter == 'All' || (_filter == 'Open' ? !t.done : t.done)).toList();
    Color pc(String x) => x == 'high' ? Colors.redAccent : x == 'medium' ? DT.amber : DT.teal;

    Widget card(TaskItem t) {
      final due = t.due == null
          ? ''
          : ' \u00b7 due ${DateFormat('d MMM').format(t.due!)}${t.dueMinutes == null ? '' : ' ${Prefs.i.timeFmt.format(DateTime(2000, 1, 1, t.dueMinutes! ~/ 60, t.dueMinutes! % 60))}'}';
      return DTCard(
        onTap: () => showCreateSheet(context, editing: t),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Row(children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              final finishing = !t.done;
              final last = finishing && s.tasks.where((x) => !x.done && x.id != t.id).isEmpty;
              s.toggleTask(t);
              if (last) {
                showCelebration(context, message: 'All tasks done!');
                CharacterBus.i.react(CharMood.dancing);
              } else {
                showToast(context, finishing ? 'Task completed' : 'Task reopened');
                if (finishing) CharacterBus.i.react(CharMood.happy);
              }
            },
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeInOut,
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: t.done ? DT.accent : null,
                  border: Border.all(color: t.done ? DT.accent : p.muted, width: 2),
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Center(child: AnimatedTick(done: t.done, size: 18)),
              ),
            ),
          ),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t.title, style: TextStyle(fontWeight: FontWeight.w600, decoration: t.done ? TextDecoration.lineThrough : null, color: t.done ? p.muted : p.text)),
              Row(children: [
                Container(width: 8, height: 8, decoration: BoxDecoration(shape: BoxShape.circle, color: pc(t.priority))),
                const SizedBox(width: 6),
                Text('${t.priority}$due${t.overdue ? ' \u00b7 overdue' : ''}', style: TextStyle(color: t.overdue ? Colors.redAccent : p.muted, fontSize: 12)),
              ]),
            ]),
          ),
          IconButton(
            icon: Icon(Icons.delete_outline, color: p.muted),
            onPressed: () async {
              if (await confirmDelete(context, 'this task')) {
                if (mounted) setState(() => _removing.add(t.id));
                await Future.delayed(const Duration(milliseconds: 250));
                s.deleteTask(t.id);
                _removing.remove(t.id);
                if (mounted) showToast(context, 'Task deleted', icon: Icons.delete_outline);
              }
            },
          ),
        ]),
      );
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      PageHeader('Tasks', '${s.openTasks} open tasks \u00b7 ${s.habitsToGo} habits to go'),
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
      AnimatedSize(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeInOut,
        alignment: Alignment.topCenter,
        child: _dragging
            ? Padding(
                padding: const EdgeInsets.only(top: 14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Drop on a priority', style: TextStyle(color: p.muted, fontSize: 12, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 6),
                  Row(children: [
                    _zone(s, 'high', 'High', Colors.redAccent),
                    _zone(s, 'medium', 'Medium', DT.amber),
                    _zone(s, 'low', 'Low', DT.teal),
                  ]),
                ]),
              )
            : const SizedBox(width: double.infinity),
      ),
      const SizedBox(height: 16),
      if (list.isEmpty)
        Center(
          child: Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Column(children: [
              const Floating(child: Icon(Icons.task_alt, size: 48, color: DT.accent)),
              const EmptyNote('No tasks here.'),
            ]),
          ),
        ),
      for (final t in list)
        ShrinkOut(
          gone: _removing.contains(t.id),
          child: LongPressDraggable<TaskItem>(
            data: t,
            onDragStarted: () {
              HapticFeedback.selectionClick();
              setState(() => _dragging = true);
            },
            onDragEnd: (_) => setState(() => _dragging = false),
            feedback: Material(
              color: Colors.transparent,
              child: Container(
                width: MediaQuery.of(context).size.width - 40,
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                decoration: BoxDecoration(
                  color: p.card,
                  border: Border.all(color: DT.accent),
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.25), blurRadius: 18, offset: const Offset(0, 8))],
                ),
                child: Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              ),
            ),
            childWhenDragging: Opacity(opacity: 0.3, child: card(t)),
            child: SwipeActions(
              id: t.id,
              done: t.done,
              onComplete: () {
                final finishing = !t.done;
                s.toggleTask(t);
                showToast(context, finishing ? 'Task completed' : 'Task reopened');
              },
              onEdit: () => showCreateSheet(context, editing: t),
              onDelete: () async {
                if (await confirmDelete(context, 'this task')) {
                  if (mounted) setState(() => _removing.add(t.id));
                  await Future.delayed(const Duration(milliseconds: 250));
                  s.deleteTask(t.id);
                  _removing.remove(t.id);
                  if (mounted) showToast(context, 'Task deleted', icon: Icons.delete_outline);
                }
              },
              child: RepaintBoundary(child: card(t)),
            ),
          ),
        ),
    ]);
  }
}