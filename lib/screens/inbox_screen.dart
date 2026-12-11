import 'package:flutter/material.dart';
import '../state/inbox.dart';
import '../state/prefs.dart';
import '../theme.dart';
import '../widgets/common.dart';

class InboxScreen extends StatefulWidget {
  const InboxScreen({super.key});
  @override
  State<InboxScreen> createState() => _InboxScreenState();
}

class _InboxScreenState extends State<InboxScreen> {
  @override
  void initState() {
    super.initState();
    Inbox.i.sync();
  }

  IconData _icon(String kind) => kind == 'task' ? Icons.checklist : (kind == 'countdown' ? Icons.track_changes : Icons.event);

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return ListenableBuilder(
      listenable: Inbox.i,
      builder: (context, _) {
        final items = Inbox.i.history;
        return Scaffold(
          appBar: AppBar(
            title: const Text('Notifications'),
            actions: [
              if (Inbox.i.unread > 0)
                TextButton(onPressed: Inbox.i.markAllRead, child: const Text('Mark all read')),
              if (items.isNotEmpty)
                IconButton(
                  tooltip: 'Clear all',
                  icon: const Icon(Icons.delete_sweep_outlined),
                  onPressed: () async {
                    if (await confirmDelete(context, 'all notifications')) Inbox.i.deleteAll();
                  },
                ),
            ],
          ),
          body: items.isEmpty
              ? Center(child: Text('No notifications yet.\nReminders appear here after they ring.', textAlign: TextAlign.center, style: TextStyle(color: p.muted)))
              : ListView.separated(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  itemCount: items.length,
                  separatorBuilder: (_, __) => Divider(height: 1, color: p.border),
                  itemBuilder: (context, i) {
                    final it = items[i];
                    return Dismissible(
                      key: ValueKey(it.key),
                      direction: DismissDirection.endToStart,
                      background: Container(
                        color: Colors.redAccent,
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: 20),
                        child: const Icon(Icons.delete, color: Colors.white),
                      ),
                      onDismissed: (_) => Inbox.i.delete(it.key),
                      child: ListTile(
                        onTap: () => Inbox.i.markRead(it.key),
                        leading: CircleAvatar(
                          backgroundColor: DT.accent.withOpacity(.15),
                          child: Icon(_icon(it.kind), color: DT.accent),
                        ),
                        title: Text(it.title, style: TextStyle(fontWeight: it.read ? FontWeight.w500 : FontWeight.w800)),
                        subtitle: Text('${it.body}\n${Prefs.i.dateFmt.format(it.when)} · ${Prefs.i.timeFmt.format(it.when)}', style: TextStyle(color: p.muted)),
                        isThreeLine: true,
                        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                          if (!it.read) const Icon(Icons.circle, size: 10, color: DT.accent),
                          IconButton(icon: Icon(Icons.delete_outline, color: p.muted), onPressed: () => Inbox.i.delete(it.key)),
                        ]),
                      ),
                    );
                  },
                ),
        );
      },
    );
  }
}