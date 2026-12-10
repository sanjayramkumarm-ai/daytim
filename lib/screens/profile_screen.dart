import 'package:daytim/screens/shared_calendars_screen.dart';
import 'package:daytim/screens/progress_screen.dart';
import 'package:daytim/screens/settings_screen.dart';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../services/notification_service.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'reminder_tools.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late final TextEditingController _name = TextEditingController(text: context.read<AppState>().name);

  Future<void> _pickAvatar() async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 800, imageQuality: 85);
    if (x == null || !mounted) return;
    await context.read<AppState>().uploadAvatar(File(x.path));
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final p = Palette.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const PageHeader('Profile', 'Your DayTim space'),
      DTCard(
        child: Column(children: [
          GestureDetector(
            onTap: _pickAvatar,
            child: Stack(alignment: Alignment.bottomRight, children: [
              CircleAvatar(
                radius: 48,
                backgroundColor: DT.accent,
                backgroundImage: s.avatarUrl == null ? null : NetworkImage(s.avatarUrl!),
                child: s.avatarUrl == null
                    ? Text(s.email.isEmpty ? 'D' : s.email[0].toUpperCase(), style: const TextStyle(fontSize: 36, color: Colors.white, fontWeight: FontWeight.w800))
                    : null,
              ),
              CircleAvatar(radius: 15, backgroundColor: p.card, child: const Icon(Icons.camera_alt, size: 16, color: DT.accent)),
            ]),
          ),
          const SizedBox(height: 12),
          Text(s.email, style: TextStyle(color: p.muted)),
          const SizedBox(height: 14),
          TextField(controller: _name, decoration: const InputDecoration(labelText: 'Display name')),
          const SizedBox(height: 12),
          Align(alignment: Alignment.centerRight, child: PillButton('Save', () => s.saveName(_name.text.trim()))),
        ]),
      ),
      DTCard(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Column(children: [
          SwitchListTile(title: const Text('Dark theme'), value: s.dark, activeThumbColor: DT.accent, onChanged: s.setDark),
          SwitchListTile(title: const Text('Reminders'), value: s.reminders, activeThumbColor: DT.accent, onChanged: s.setReminders),
        ]),
      ),
      const ReminderTools(),
      DTCard(onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ProgressScreen())), padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6), child: const ListTile(leading: Icon(Icons.emoji_events_outlined, color: DT.accent), title: Text('Progress'), subtitle: Text('Streak, XP, badges, mood, heatmap, weekly report'), trailing: Icon(Icons.chevron_right))),
      DTCard(onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SharedCalendarsScreen())), padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6), child: const ListTile(leading: Icon(Icons.groups_outlined, color: DT.accent), title: Text('Shared calendars'), subtitle: Text('Share with family and friends, invitations'), trailing: Icon(Icons.chevron_right))),
      DTCard(onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen())), padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6), child: const ListTile(leading: Icon(Icons.settings_outlined, color: DT.accent), title: Text('Settings'), subtitle: Text('Account, appearance, reminders, backup, privacy'), trailing: Icon(Icons.chevron_right))),
      OutlinedButton.icon(
        onPressed: s.signOut,
        icon: const Icon(Icons.logout),
        label: const Text('Sign out'),
        style: OutlinedButton.styleFrom(foregroundColor: DT.accent, side: const BorderSide(color: DT.accent), shape: const StadiumBorder(), padding: const EdgeInsets.symmetric(vertical: 14)),
      ),
    ]);
  }
}
