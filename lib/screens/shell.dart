import 'package:daytim/widgets/motion.dart';
import 'package:daytim/widgets/inbox_sheet.dart';
import 'package:daytim/state/inbox.dart';
import 'package:daytim/state/prefs.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/create_sheet.dart';
import 'today_screen.dart';
import 'calendar_screen.dart';
import 'tasks_screen.dart';
import 'habits_screen.dart';
import 'countdowns_screen.dart';
import 'insights_screen.dart';
import 'profile_screen.dart';
import 'search_screen.dart';

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _i = 0;
  static const _labels = ['Today', 'Calendar', 'Tasks', 'Habits', 'Countdowns', 'Insights', 'Profile'];
  final _pages = const [TodayScreen(), CalendarScreen(), TasksScreen(), HabitsScreen(), CountdownsScreen(), InsightsScreen(), ProfileScreen()];

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final p = Palette.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text('DayTim', style: serif(context, size: 24)),
        actions: [
          IconButton(icon: const Icon(Icons.search), onPressed: () => showSearch(context: context, delegate: DaySearch(context))),
          IconButton(
            icon: Icon(s.dark ? Icons.dark_mode_outlined : Icons.light_mode_outlined),
            onPressed: () => s.setDark(!s.dark),
          ),
          ListenableBuilder(listenable: Inbox.i, builder: (context, _) => IconButton(icon: Badge(isLabelVisible: Inbox.i.unread > 0, label: Text('${Inbox.i.unread}'), child: const Icon(Icons.notifications_none)), onPressed: () => showInboxSheet(context))),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(52),
          child: SizedBox(
            height: 52,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              itemCount: _labels.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, i) => ChoiceChip(
                label: Text(_labels[i]),
                selected: _i == i,
                onSelected: (_) => setState(() => _i = i),
                selectedColor: DT.accent.withValues(alpha: .2),
                backgroundColor: p.card,
                side: BorderSide(color: _i == i ? DT.accent : p.border),
                shape: const StadiumBorder(),
                showCheckmark: false,
              ),
            ),
          ),
        ),
      ),
      body: s.loading
          ? const Center(child: CircularProgressIndicator(color: DT.accent))
          : RefreshIndicator(
              color: DT.accent,
              onRefresh: () => s.load(silent: true),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 120),
                children: [
                  if (s.error != null)
                    Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: Colors.red.withValues(alpha: .12), borderRadius: BorderRadius.circular(12)),
                      child: Text(s.error!, style: const TextStyle(color: Colors.redAccent, fontSize: 12)),
                    ),
                  AnimatedSwitcher(
                    duration: motionReduced(context) ? Duration.zero : const Duration(milliseconds: 300),
                    switchInCurve: Curves.easeInOut,
                    switchOutCurve: Curves.easeInOut,
                    transitionBuilder: (c, a) => FadeTransition(opacity: a, child: ScaleTransition(scale: Tween<double>(begin: 0.97, end: 1.0).animate(a), child: c)),
                    child: KeyedSubtree(key: ValueKey(_i), child: _pages[_i]),
                  ),
                ],
              ),
            ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      floatingActionButton: FloatingActionButton(
        backgroundColor: DT.accent,
        foregroundColor: Colors.white,
        shape: const CircleBorder(),
        onPressed: () => showCreateSheet(context),
        child: const Icon(Icons.add, size: 30),
      ),
      bottomNavigationBar: BottomAppBar(
        color: p.card,
        shape: const CircularNotchedRectangle(),
        notchMargin: 8,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _nav(0, Icons.home_outlined, 'Home'),
            _nav(1, Icons.calendar_month_outlined, 'Calendar'),
            const SizedBox(width: 48),
            _nav(2, Icons.checklist, 'Tasks'),
            _nav(3, Icons.local_fire_department_outlined, 'Habits'),
          ],
        ),
      ),
    );
  }

  Widget _nav(int i, IconData icon, String label) {
    final on = _i == i;
    final c = on ? DT.accent : Palette.of(context).muted;
    return InkWell(
      onTap: () => setState(() => _i = i),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          AnimatedScale(scale: on ? 1.15 : 1.0, duration: const Duration(milliseconds: 200), curve: Curves.easeOutBack, child: Icon(icon, color: c)),
          Text(label, style: TextStyle(fontSize: 11, color: c, fontWeight: FontWeight.w600)),
          AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeInOut,
            margin: const EdgeInsets.only(top: 2),
            height: 3,
            width: on ? 18 : 0,
            decoration: BoxDecoration(color: DT.accent, borderRadius: BorderRadius.circular(2)),
          ),
        ]),
      ),
    );
  }

  void _showNotifications(BuildContext context, AppState s) {
    final p = Palette.of(context);
    final items = <String>[];
    for (final t in s.tasks.where((t) => !t.done)) {
      items.add('Task: ${t.title}${t.due == null ? '' : ' - due ${DateFormat('d MMM').format(t.due!)}'}');
    }
    final c = s.nextCountdown;
    if (c != null) items.add('Countdown: ${c.title} in ${c.daysLeft} days');
    for (final e in s.eventsOn(DateTime.now())) {
      items.add('Today ${Prefs.i.timeFmt.format(e.startsAt)}: ${e.title}');
    }
    showModalBottomSheet(
      context: context,
      backgroundColor: p.card,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Notifications', style: serif(context, size: 24)),
          const SizedBox(height: 12),
          if (items.isEmpty) Text('You are all caught up.', style: TextStyle(color: p.muted)),
          for (final i in items)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(border: Border.all(color: p.border), borderRadius: BorderRadius.circular(14)),
              child: Text(i),
            ),
        ]),
      ),
    );
  }
}
