import 'package:flutter/material.dart';
import '../state/inbox.dart';
import '../state/prefs.dart';
import '../theme.dart';
import 'common.dart';

/// The "Notifications" bottom popup. Swipe a notification to delete it.
bool _inboxOpen = false;

Future<void> showInboxSheet(BuildContext context) {
  if (_inboxOpen) return Future.value();
  _inboxOpen = true;
  return _showInbox(context).whenComplete(() => _inboxOpen = false);
}

Future<void> _showInbox(BuildContext context) {
  final p = Palette.of(context);
  Inbox.i.sync();
  Inbox.i.markAllRead();
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: p.card,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (_) => const _InboxSheet(),
  );
}

class _InboxSheet extends StatelessWidget {
  const _InboxSheet();

  IconData _icon(String kind) => kind == 'habit' ? Icons.local_fire_department_outlined : kind == 'task' ? Icons.checklist : (kind == 'countdown' ? Icons.track_changes : Icons.event);

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.75),
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 24, 20, MediaQuery.of(context).padding.bottom + 16),
        child: ListenableBuilder(
          listenable: Inbox.i,
          builder: (context, _) {
            final items = Inbox.i.history;
            return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Text('Notifications', style: serif(context, size: 26)),
                if (items.isNotEmpty)
                  TextButton(
                    onPressed: () async {
                      if (await confirmDelete(context, 'all notifications')) Inbox.i.deleteAll();
                    },
                    child: const Text('Clear all'),
                  ),
              ]),
              const SizedBox(height: 12),
              if (items.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Center(child: Text('No notifications yet', style: TextStyle(color: p.muted))),
                )
              else ...[
                Text('Swipe a notification to delete it', style: TextStyle(color: p.muted, fontSize: 12)),
                const SizedBox(height: 10),
                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: items.length,
                    itemBuilder: (context, i) {
                      final it = items[i];
                      final bg = Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        decoration: BoxDecoration(color: Colors.redAccent, borderRadius: BorderRadius.circular(16)),
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        alignment: Alignment.centerRight,
                        child: const Icon(Icons.delete, color: Colors.white),
                      );
                      return Dismissible(
                        key: ValueKey(it.key),
                        background: bg,
                        secondaryBackground: bg,
                        onDismissed: (_) => Inbox.i.delete(it.key),
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(color: p.card, border: Border.all(color: p.border), borderRadius: BorderRadius.circular(16)),
                          child: Row(children: [
                            Icon(_icon(it.kind), color: DT.accent),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(it.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                                const SizedBox(height: 2),
                                Text(it.body, style: TextStyle(color: p.muted)),
                                const SizedBox(height: 4),
                                Text('${Prefs.i.dateFmt.format(it.when)} · ${Prefs.i.timeFmt.format(it.when)}', style: TextStyle(color: p.muted, fontSize: 12)),
                              ]),
                            ),
                          ]),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ]);
          },
        ),
      ),
    );
  }
}