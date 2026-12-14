import 'package:daytim/widgets/motion3.dart';
import 'package:daytim/widgets/day_event_dialog.dart';
import 'package:daytim/state/prefs.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/create_sheet.dart';

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});
  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  late DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final p = Palette.of(context);
    final first = _month;
    final days = DateUtils.getDaysInMonth(first.year, first.month);
    final lead = first.weekday - 1; // Monday first
    final cells = lead + days;
    final selected = s.selectedDay;

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      PageHeader('Calendar', DateFormat('EEEE, d MMMM y').format(DateTime.now())),
      DTCard(
        child: Column(children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            IconButton.outlined(onPressed: () => setState(() => _month = DateTime(_month.year, _month.month - 1)), icon: const Icon(Icons.chevron_left)),
            Text(DateFormat('MMMM y').format(_month), style: serif(context, size: 22)),
            IconButton.outlined(onPressed: () => setState(() => _month = DateTime(_month.year, _month.month + 1)), icon: const Icon(Icons.chevron_right)),
          ]),
          const SizedBox(height: 12),
          Row(children: [for (final d in ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun']) Expanded(child: Center(child: Text(d, style: TextStyle(color: p.muted, fontSize: 12))))]),
          const SizedBox(height: 6),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: cells,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 7, mainAxisSpacing: 6, crossAxisSpacing: 6),
            itemBuilder: (_, i) {
              if (i < lead) return const SizedBox();
              final d = DateTime(first.year, first.month, i - lead + 1);
              final isToday = sameDay(d, DateTime.now());
              final isSel = sameDay(d, selected);
              return GestureDetector(
                onTap: () { s.selectDay(d); showDayEventDialog(context, d); },
                child: AnimatedScale(scale: isSel ? 1.08 : 1.0, duration: const Duration(milliseconds: 200), curve: Curves.easeOutBack, child: AnimatedContainer(duration: const Duration(milliseconds: 200), curve: Curves.easeInOut,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    color: isSel ? DT.accent.withValues(alpha: .2) : null,
                    border: Border.all(color: isSel || isToday ? DT.accent : p.border),
                  ),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Text('${d.day}', style: TextStyle(fontWeight: FontWeight.w700, color: isToday ? DT.accent : p.text)),
                    const SizedBox(height: 2),
                    Container(width: 5, height: 5, decoration: BoxDecoration(shape: BoxShape.circle, color: s.hasEvents(d) ? DT.accent : Colors.transparent)),
                  ]),
                )),
              );
            },
          ),
        ]),
      ),
      DTCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Selected day', style: TextStyle(color: p.muted)),
          const SizedBox(height: 4),
          Text(DateFormat('EEEE, d MMMM').format(selected), style: serif(context, size: 22)),
          const SizedBox(height: 10),
          if (s.eventsOn(selected).isEmpty) Text('No events. Tap + to add one.', style: TextStyle(color: p.muted)),
          for (final e in s.eventsOn(selected)) EventTile(e, deletable: true),
        ]),
      ),
    ]);
  }
}

class EventTile extends StatelessWidget {
  final EventItem e;
  final bool deletable;
  const EventTile(this.e, {super.key, this.deletable = false});

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final sub = [
      Prefs.i.timeFmt.format(e.startsAt),
      if (e.repeats) 'repeats ${e.repeatRule}',
      if (e.notes.isNotEmpty) e.notes,
    ].join(' \u00b7 ');
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => showCreateSheet(context, editing: e),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(border: Border.all(color: p.border), borderRadius: BorderRadius.circular(16)),
        clipBehavior: Clip.antiAlias,
        child: Column(children: [
          if (e.imageUrl != null) Image.network(e.imageUrl!, height: 140, width: double.infinity, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox()),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              Container(width: 6, height: 40, decoration: BoxDecoration(color: Color(e.color), borderRadius: BorderRadius.circular(4))),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Flexible(child: Text(e.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
                    if (e.remindMinutes != null) Padding(padding: const EdgeInsets.only(left: 6), child: Icon(Icons.notifications_active_outlined, size: 15, color: p.muted)),
                  ]),
                  Text(sub, style: TextStyle(color: p.muted, fontSize: 13)),
                ]),
              ),
              if (deletable)
                IconButton(
                  icon: Icon(Icons.delete_outline, color: p.muted),
                  onPressed: () async {
                    if (await confirmDelete(context, 'this event')) {
                      context.read<AppState>().deleteEvent(e.id);
                      showToast(context, 'Event deleted', icon: Icons.delete_outline);
                    }
                  },
                ),
            ]),
          ),
        ]),
      ),
    );
  }
}