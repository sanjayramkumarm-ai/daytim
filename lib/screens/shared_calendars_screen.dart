import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/models.dart';
import '../state/prefs.dart';
import '../state/shared_calendars.dart';
import '../theme.dart';
import '../widgets/common.dart';

const _palette = <int>[0xFFE8501F, 0xFF3B82F6, 0xFF8B5CF6, 0xFF22C55E, 0xFFF59E0B, 0xFFEF4444];
const _repeats = <String, String>{'Never': 'none', 'Daily': 'daily', 'Weekly': 'weekly', 'Monthly': 'monthly', 'Yearly': 'yearly'};

void _snack(BuildContext c, String t) => ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(t)));

Future<bool> _confirm(BuildContext c, String title, String message, String action) async {
  final r = await showDialog<bool>(
    context: c,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(action, style: const TextStyle(color: Colors.redAccent))),
      ],
    ),
  );
  return r ?? false;
}

Widget _field(String label, String value, IconData icon, VoidCallback onTap) => InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: InputDecorator(decoration: InputDecoration(labelText: label, suffixIcon: Icon(icon, size: 20)), child: Text(value)),
    );

Widget _chips<T>(List<MapEntry<String, T>> items, T value, void Function(T) onPick) => Wrap(spacing: 8, runSpacing: 4, children: [
      for (final it in items)
        ChoiceChip(
          label: Text(it.key),
          selected: value == it.value,
          onSelected: (_) => onPick(it.value),
          selectedColor: DT.accent.withOpacity(.2),
          shape: const StadiumBorder(),
          showCheckmark: false,
        ),
    ]);

// ───────────────────────── list of calendars ─────────────────────────
class SharedCalendarsScreen extends StatefulWidget {
  const SharedCalendarsScreen({super.key});
  @override
  State<SharedCalendarsScreen> createState() => _SharedCalendarsScreenState();
}

class _SharedCalendarsScreenState extends State<SharedCalendarsScreen> {
  @override
  void initState() {
    super.initState();
    SharedCals.i.load();
  }

  Future<void> _create() async {
    final name = TextEditingController();
    var color = _palette[0];
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('New shared calendar'),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            TextField(controller: name, autofocus: true, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(labelText: 'Name (e.g. Family)')),
            const SizedBox(height: 16),
            Wrap(spacing: 10, children: [
              for (final c in _palette)
                GestureDetector(
                  onTap: () => set(() => color = c),
                  child: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(color: Color(c), shape: BoxShape.circle, border: Border.all(color: color == c ? Theme.of(ctx).colorScheme.onSurface : Colors.transparent, width: 3)),
                  ),
                ),
            ]),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Create')),
          ],
        ),
      ),
    );
    if (ok != true || name.text.trim().isEmpty) return;
    final err = await SharedCals.i.createCalendar(name.text.trim(), color);
    if (mounted && err != null) _snack(context, err);
  }

  Widget _tile(BuildContext context, SharedCalendar c) {
    final sc = SharedCals.i;
    final p = Palette.of(context);
    final owner = c.ownerId == sc.uid;
    final count = sc.membersOf(c.id).where((m) => m.status == 'accepted').length + 1;
    final role = owner ? 'Owner' : (sc.canEdit(c) ? 'Can edit' : 'Can view');
    return DTCard(
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SharedCalendarScreen(calendarId: c.id))),
      child: Row(children: [
        Container(width: 8, height: 44, decoration: BoxDecoration(color: Color(c.color), borderRadius: BorderRadius.circular(4))),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(c.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
            Text('$role · $count ${count == 1 ? 'person' : 'people'}', style: TextStyle(color: p.muted)),
          ]),
        ),
        const Icon(Icons.chevron_right),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Shared calendars')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _create,
        backgroundColor: DT.accent,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('New calendar'),
      ),
      body: ListenableBuilder(
        listenable: SharedCals.i,
        builder: (context, _) {
          final sc = SharedCals.i;
          final mine = sc.calendars.where((c) => c.ownerId == sc.uid).toList();
          final shared = sc.calendars.where((c) => c.ownerId != sc.uid && sc.isJoined(c)).toList();
          return RefreshIndicator(
            onRefresh: sc.load,
            child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(16, 16, 16, 100), children: [
              if (sc.error != null) DTCard(child: Text(sc.error!, style: const TextStyle(color: Colors.redAccent))),
              if (sc.loading && sc.calendars.isEmpty) const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())),
              for (final inv in sc.invites)
                DTCard(
                  color: DT.accent.withOpacity(.12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Invitation: ${sc.calendarName(inv.calendarId)}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
                    const SizedBox(height: 4),
                    Text(inv.role == 'edit' ? 'You can view and edit events' : 'You can view events', style: TextStyle(color: p.muted)),
                    const SizedBox(height: 12),
                    Row(children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () async {
                            final err = await sc.removeMember(inv.id);
                            if (context.mounted && err != null) _snack(context, err);
                          },
                          child: const Text('Decline'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton(
                          style: FilledButton.styleFrom(backgroundColor: DT.accent),
                          onPressed: () async {
                            final err = await sc.accept(inv.id);
                            if (context.mounted) _snack(context, err ?? 'Joined');
                          },
                          child: const Text('Accept'),
                        ),
                      ),
                    ]),
                  ]),
                ),
              if (mine.isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(4, 8, 4, 8), child: Text('My calendars', style: TextStyle(color: p.muted, fontWeight: FontWeight.w600))),
              for (final c in mine) _tile(context, c),
              if (shared.isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(4, 8, 4, 8), child: Text('Shared with me', style: TextStyle(color: p.muted, fontWeight: FontWeight.w600))),
              for (final c in shared) _tile(context, c),
              if (!sc.loading && sc.error == null && mine.isEmpty && shared.isEmpty && sc.invites.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text('No shared calendars yet.\nTap "New calendar", then invite family or friends by email.', textAlign: TextAlign.center, style: TextStyle(color: p.muted)),
                ),
            ]),
          );
        },
      ),
    );
  }
}

// ───────────────────────── one calendar ─────────────────────────
class SharedCalendarScreen extends StatelessWidget {
  final String calendarId;
  const SharedCalendarScreen({super.key, required this.calendarId});

  Future<void> _invite(BuildContext context, SharedCalendar cal) async {
    final email = TextEditingController();
    var role = 'edit';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('Invite by email'),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            TextField(controller: email, autofocus: true, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email address')),
            const SizedBox(height: 16),
            _chips<String>([MapEntry('Can edit', 'edit'), MapEntry('Can view', 'view')], role, (v) => set(() => role = v)),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Invite')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    final err = await SharedCals.i.invite(cal.id, email.text, role);
    if (!context.mounted) return;
    _snack(context, err ?? 'Invitation saved. Ask them to sign in with that email and open Profile > Shared calendars.');
  }

  Future<void> _eventDialog(BuildContext context, SharedCalendar cal, {SharedEvent? edit, DateTime? day}) async {
    final it = edit?.item;
    final title = TextEditingController(text: it?.title ?? '');
    DateTime date = it?.startsAt ?? day ?? DateTime.now();
    TimeOfDay time = it == null ? const TimeOfDay(hour: 9, minute: 0) : TimeOfDay.fromDateTime(it.startsAt);
    String repeat = it?.repeatRule ?? 'none';
    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: Text(edit == null ? 'Add event' : 'Edit event'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: title, autofocus: edit == null, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(labelText: 'Title')),
              const SizedBox(height: 14),
              _field('Date', Prefs.i.dateFmt.format(date), Icons.calendar_today_outlined, () async {
                final d = await showDatePicker(context: ctx, initialDate: date, firstDate: DateTime(2000), lastDate: DateTime(2100));
                if (d != null) set(() => date = d);
              }),
              const SizedBox(height: 14),
              _field('Time', time.format(ctx), Icons.access_time, () async {
                final t = await showTimePicker(context: ctx, initialTime: time);
                if (t != null) set(() => time = t);
              }),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                value: repeat,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Repeat'),
                items: [for (final e in _repeats.entries) DropdownMenuItem(value: e.value, child: Text(e.key))],
                onChanged: (v) => set(() => repeat = v ?? 'none'),
              ),
            ]),
          ),
          actions: [
            if (edit != null)
              TextButton(
                onPressed: () async {
                  Navigator.pop(ctx);
                  final err = await SharedCals.i.deleteEvent(edit.id);
                  if (context.mounted && err != null) _snack(context, err);
                },
                child: const Text('Delete', style: TextStyle(color: Colors.redAccent)),
              ),
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            TextButton(
              onPressed: () async {
                final t = title.text.trim();
                if (t.isEmpty) return;
                Navigator.pop(ctx);
                final at = DateTime(date.year, date.month, date.day, time.hour, time.minute);
                final err = edit == null
                    ? await SharedCals.i.addEvent(cal.id, t, at, cal.color, repeat)
                    : await SharedCals.i.updateEvent(edit.id, t, at, repeat);
                if (context.mounted && err != null) _snack(context, err);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return ListenableBuilder(
      listenable: SharedCals.i,
      builder: (context, _) {
        final sc = SharedCals.i;
        final cal = sc.byId(calendarId);
        if (cal == null) {
          return Scaffold(appBar: AppBar(), body: const Center(child: Text('This calendar is no longer available')));
        }
        final owner = cal.ownerId == sc.uid;
        final canEdit = sc.canEdit(cal);
        final list = sc.upcoming(cal.id);
        final children = <Widget>[];
        DateTime? last;
        for (final e in list) {
          if (last == null || !sameDay(last, e.key)) {
            children.add(Padding(
              padding: const EdgeInsets.fromLTRB(4, 12, 4, 6),
              child: Text(DateFormat('EEEE, d MMM').format(e.key), style: TextStyle(color: p.muted, fontWeight: FontWeight.w600)),
            ));
            last = e.key;
          }
          final ev = e.value;
          children.add(GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: canEdit ? () => _eventDialog(context, cal, edit: ev) : null,
            child: Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(border: Border.all(color: p.border), borderRadius: BorderRadius.circular(16)),
              child: Row(children: [
                Container(width: 6, height: 38, decoration: BoxDecoration(color: Color(cal.color), borderRadius: BorderRadius.circular(4))),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(ev.item.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                    Text('${Prefs.i.timeFmt.format(ev.item.startsAt)}${ev.item.repeats ? ' · repeats ${ev.item.repeatRule}' : ''}', style: TextStyle(color: p.muted, fontSize: 13)),
                  ]),
                ),
                if (canEdit) Icon(Icons.edit_outlined, size: 18, color: p.muted),
              ]),
            ),
          ));
        }
        final mem = sc.membersOf(cal.id);
        return Scaffold(
          appBar: AppBar(title: Text(cal.name)),
          floatingActionButton: canEdit
              ? FloatingActionButton.extended(
                  onPressed: () => _eventDialog(context, cal),
                  backgroundColor: DT.accent,
                  foregroundColor: Colors.white,
                  icon: const Icon(Icons.add),
                  label: const Text('Add event'),
                )
              : null,
          body: RefreshIndicator(
            onRefresh: sc.load,
            child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(16, 8, 16, 100), children: [
              if (!canEdit) Padding(padding: const EdgeInsets.only(bottom: 4), child: Text('You can view this calendar but not change it.', style: TextStyle(color: p.muted))),
              Padding(padding: const EdgeInsets.fromLTRB(4, 8, 4, 4), child: Text('Upcoming (next 60 days)', style: serif(context, size: 22))),
              if (list.isEmpty) Padding(padding: const EdgeInsets.all(16), child: Text('No events yet.', style: TextStyle(color: p.muted))),
              ...children,
              const SizedBox(height: 20),
              Padding(padding: const EdgeInsets.fromLTRB(4, 8, 4, 4), child: Text('Members', style: serif(context, size: 22))),
              ListTile(leading: const CircleAvatar(child: Icon(Icons.star, size: 18)), title: Text(owner ? 'You' : 'Owner'), subtitle: const Text('Owner')),
              for (final m in mem)
                ListTile(
                  leading: CircleAvatar(child: Text(m.email[0].toUpperCase())),
                  title: Text(m.email == sc.myEmail ? '${m.email} (you)' : m.email),
                  subtitle: Text('${m.role == 'edit' ? 'Can edit' : 'Can view'}${m.status == 'pending' ? ' · invitation pending' : ''}'),
                  trailing: owner
                      ? PopupMenuButton<String>(
                          onSelected: (v) async {
                            final err = v == 'remove' ? await sc.removeMember(m.id) : await sc.setRole(m.id, v);
                            if (context.mounted && err != null) _snack(context, err);
                          },
                          itemBuilder: (_) => const [
                            PopupMenuItem(value: 'edit', child: Text('Can edit')),
                            PopupMenuItem(value: 'view', child: Text('Can view')),
                            PopupMenuItem(value: 'remove', child: Text('Remove')),
                          ],
                        )
                      : null,
                ),
              if (owner)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: OutlinedButton.icon(onPressed: () => _invite(context, cal), icon: const Icon(Icons.person_add_alt_1_outlined), label: const Text('Invite by email')),
                ),
              const SizedBox(height: 16),
              if (owner)
                TextButton.icon(
                  onPressed: () async {
                    if (!await confirmDelete(context, 'this calendar and all its events')) return;
                    final nav = Navigator.of(context);
                    final err = await sc.deleteCalendar(cal.id);
                    if (err != null) {
                      if (context.mounted) _snack(context, err);
                    } else {
                      nav.pop();
                    }
                  },
                  icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                  label: const Text('Delete calendar', style: TextStyle(color: Colors.redAccent)),
                )
              else
                TextButton.icon(
                  onPressed: () async {
                    final mine = sc.myMembership(cal.id);
                    if (mine == null) return;
                    if (!await _confirm(context, 'Leave this calendar?', 'You will no longer see its events.', 'Leave')) return;
                    final nav = Navigator.of(context);
                    final err = await sc.removeMember(mine.id);
                    if (err != null) {
                      if (context.mounted) _snack(context, err);
                    } else {
                      nav.pop();
                    }
                  },
                  icon: const Icon(Icons.logout, color: Colors.redAccent),
                  label: const Text('Leave calendar', style: TextStyle(color: Colors.redAccent)),
                ),
            ]),
          ),
        );
      },
    );
  }
}