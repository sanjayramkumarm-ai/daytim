import 'package:daytim/state/prefs.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../state/app_state.dart';
import '../widgets/create_sheet.dart';

class DaySearch extends SearchDelegate<void> {
  final BuildContext appContext;
  DaySearch(this.appContext) : super(searchFieldLabel: 'Search events, tasks, habits...');

  @override
  List<Widget>? buildActions(BuildContext context) => [
        if (query.isNotEmpty) IconButton(icon: const Icon(Icons.clear), onPressed: () => query = ''),
      ];

  @override
  Widget? buildLeading(BuildContext context) => IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => close(context, null));

  @override
  Widget buildResults(BuildContext context) => _list(context);

  @override
  Widget buildSuggestions(BuildContext context) => _list(context);

  Widget _list(BuildContext context) {
    final s = appContext.read<AppState>();
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return const Center(child: Text('Type to search your plan'));

    bool hit(String a, [String b = '']) => a.toLowerCase().contains(q) || b.toLowerCase().contains(q);
    final tiles = <Widget>[];

    void add(IconData icon, String title, String subtitle, Object item) {
      tiles.add(ListTile(
        leading: Icon(icon),
        title: Text(title),
        subtitle: Text(subtitle),
        onTap: () {
          close(context, null);
          showCreateSheet(appContext, editing: item);
        },
      ));
    }

    for (final e in s.events.where((e) => hit(e.title, e.notes))) {
      add(Icons.event, e.title, '${DateFormat('EEE, d MMM y').format(e.startsAt)} \u00b7 ${Prefs.i.timeFmt.format(e.startsAt)}${e.repeats ? ' \u00b7 repeats ${e.repeatRule}' : ''}', e);
    }
    for (final t in s.tasks.where((t) => hit(t.title))) {
      add(Icons.checklist, t.title, '${t.done ? 'Done' : 'Open'} \u00b7 ${t.priority}${t.due == null ? '' : ' \u00b7 due ${DateFormat('d MMM').format(t.due!)}'}', t);
    }
    for (final h in s.habits.where((h) => hit(h.title))) {
      add(Icons.local_fire_department_outlined, h.title, '${s.streak(h.id)} day streak', h);
    }
    for (final c in s.countdowns.where((c) => hit(c.title, c.note))) {
      add(Icons.track_changes, c.title, DateFormat('EEE, d MMM y').format(c.target), c);
    }

    if (tiles.isEmpty) return const Center(child: Text('Nothing found'));
    return ListView(children: tiles);
  }
}