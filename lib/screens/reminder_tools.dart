import 'package:flutter/material.dart';
import '../services/notification_service.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Test buttons and permission shortcuts for reminders and call alerts.
class ReminderTools extends StatelessWidget {
  const ReminderTools({super.key});

  void _snack(BuildContext c, String t) =>
      ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(t)));

  @override
  Widget build(BuildContext context) {
    return DTCard(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: Column(children: [
        ListTile(
          leading: const Icon(Icons.notifications_active_outlined, color: DT.accent),
          title: const Text('Send a test reminder'),
          subtitle: const Text('A normal notification in 10 seconds'),
          onTap: () async {
            await NotificationService.requestPermission();
            await NotificationService.testIn(10);
            if (context.mounted) _snack(context, 'Test reminder in 10 seconds. Lock the phone now.');
          },
        ),
        ListTile(
          leading: const Icon(Icons.ring_volume, color: DT.accent),
          title: const Text('Test call alert'),
          subtitle: const Text('Lock the phone, it rings in 10 seconds'),
          onTap: () async {
            await NotificationService.requestPermission();
            await NotificationService.testIn(10, call: true);
            if (context.mounted) _snack(context, 'Call alert in 10 seconds. Lock the phone now.');
          },
        ),
        ListTile(
          leading: const Icon(Icons.phone_in_talk_outlined, color: DT.accent),
          title: const Text('Allow full-screen call alerts'),
          subtitle: const Text('Opens the Android permission page'),
          onTap: () => NotificationService.openFullScreenSettings(),
        ),
        ListTile(
          leading: const Icon(Icons.verified_user_outlined, color: DT.accent),
          title: const Text('Check reminder permissions'),
          onTap: () async {
            final st = await NotificationService.status();
            if (!context.mounted) return;
            showDialog(
              context: context,
              builder: (ctx) => AlertDialog(
                title: const Text('Reminder permissions'),
                content: Text(st.entries.map((e) => '${e.value ? "OK " : "OFF"}  ${e.key}').join('\n')),
                actions: [
                  TextButton(
                    onPressed: () async {
                      await NotificationService.requestPermission();
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                    child: const Text('Allow'),
                  ),
                  TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
                ],
              ),
            );
          },
        ),
      ]),
    );
  }
}
