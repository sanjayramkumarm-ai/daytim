import 'package:daytim/widgets/motion5.dart';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/backup_service.dart';
import '../services/notification_service.dart';
import '../state/app_state.dart';
import '../state/prefs.dart';
import '../theme.dart';
import '../widgets/app_lock.dart';
import '../widgets/common.dart';

void _snack(BuildContext c, String t) => ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(t)));

class _Page extends StatelessWidget {
  final String title;
  final List<Widget> children;
  const _Page(this.title, this.children);
  @override
  Widget build(BuildContext context) =>
      Scaffold(appBar: AppBar(title: Text(title)), body: ListView(padding: const EdgeInsets.all(16), children: children));
}

Widget _section(BuildContext c, String t) => Padding(
      padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
      child: Text(t, style: TextStyle(color: Palette.of(c).muted, fontWeight: FontWeight.w600)),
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

Widget _choice(IconData icon, String title, bool selected, VoidCallback onTap, {String? sub}) => ListTile(
      leading: Icon(icon),
      title: Text(title),
      subtitle: sub == null ? null : Text(sub),
      trailing: selected ? const Icon(Icons.check_circle, color: DT.accent) : null,
      onTap: onTap,
    );

Future<void> _mail(BuildContext c, String subject, String body) async {
  final uri = Uri.parse('mailto:$supportEmail?subject=${Uri.encodeComponent(subject)}&body=${Uri.encodeComponent(body)}');
  var ok = false;
  try {
    ok = await launchUrl(uri);
  } catch (_) {}
  if (!ok && c.mounted) {
    await Clipboard.setData(const ClipboardData(text: supportEmail));
    if (c.mounted) _snack(c, 'No email app found. Support email copied: $supportEmail');
  }
}

void _textDialog(BuildContext c, String title, String text) => showDialog(
      context: c,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(child: Text(text)),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close'))],
      ),
    );

// ───────────────────────── main list ─────────────────────────
Widget _settingsRow(BuildContext context, IconData icon, String title, String sub, Widget page, {bool last = false}) {
  final p = Palette.of(context);
  return Column(children: [
    InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => page)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: DT.accent.withOpacity(.12), borderRadius: BorderRadius.circular(14)),
            child: Icon(icon, color: DT.accent),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              const SizedBox(height: 2),
              Text(sub, style: TextStyle(color: p.muted, fontSize: 13)),
            ]),
          ),
          Icon(Icons.chevron_right, color: p.muted),
        ]),
      ),
    ),
    if (!last) Divider(height: 1, indent: 72, color: p.border),
  ]);
}

Widget _settingsGroup(BuildContext context, String title, List<Widget> rows) {
  final p = Palette.of(context);
  return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Padding(
      padding: const EdgeInsets.fromLTRB(6, 10, 6, 8),
      child: Text(title.toUpperCase(), style: TextStyle(color: p.muted, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1)),
    ),
    Container(
      decoration: BoxDecoration(color: p.card, border: Border.all(color: p.border), borderRadius: BorderRadius.circular(20)),
      child: Column(children: rows),
    ),
  ]);
}

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 32), children: [
        _settingsGroup(context, 'General', [
          _settingsRow(context, Icons.person_outline, 'Account & Profile', 'Name, email, photo, password', const AccountPage()),
          _settingsRow(context, Icons.palette_outlined, 'Appearance', 'Light, dark or system theme', const AppearancePage()),
          _settingsRow(context, Icons.auto_awesome_outlined, 'Motion', 'Speed, intensity, transition style', const MotionSettingsPage()),
          _settingsRow(context, Icons.notifications_none, 'Notifications & Reminders', 'Alerts, snooze, defaults, tests', const NotificationsPage()),
          _settingsRow(context, Icons.calendar_month_outlined, 'Calendar Preferences', 'Date and time format', const CalendarPrefsPage()),
          _settingsRow(context, Icons.language, 'Language & Region', 'App language, time zone', const LanguagePage(), last: true),
        ]),
        _settingsGroup(context, 'Data & security', [
          _settingsRow(context, Icons.storage_outlined, 'Data & Backup', 'Export, import, delete data', const DataPage()),
          _settingsRow(context, Icons.lock_outline, 'Privacy & Security', 'App lock, how your data is stored', const PrivacyPage(), last: true),
        ]),
        _settingsGroup(context, 'Support', [
          _settingsRow(context, Icons.help_outline, 'Help & Support', 'FAQs, contact, report a problem', const HelpPage()),
          _settingsRow(context, Icons.info_outline, 'About DayTim', 'Version, terms, privacy policy', const AboutPage(), last: true),
        ]),
        const SizedBox(height: 22),
        Center(child: Text('DayTim  \u00b7  v$appVersion', style: TextStyle(color: p.muted, fontSize: 12))),
      ]),
    );
  }
}

// ---------- account ----------
class AccountPage extends StatefulWidget {
  const AccountPage({super.key});
  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  late final TextEditingController _name = TextEditingController(text: context.read<AppState>().name);

  Future<void> _photo() async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 800, imageQuality: 85);
    if (x == null || !mounted) return;
    await context.read<AppState>().uploadAvatar(File(x.path));
    if (mounted) _snack(context, 'Profile photo updated');
  }

  Future<void> _saveName() async {
    await context.read<AppState>().saveName(_name.text.trim());
    if (mounted) _snack(context, 'Name saved');
  }

  Future<void> _password() async {
    final c = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Change password'),
        content: TextField(controller: c, obscureText: true, decoration: const InputDecoration(labelText: 'New password (min 6 characters)')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    if (c.text.length < 6) {
      _snack(context, 'Password must be at least 6 characters');
      return;
    }
    try {
      await Supabase.instance.client.auth.updateUser(UserAttributes(password: c.text));
      if (mounted) _snack(context, 'Password changed');
    } catch (e) {
      if (mounted) _snack(context, 'Could not change password: $e');
    }
  }

  Future<void> _signOut() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sign out?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Sign out')),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    final nav = Navigator.of(context);
    await context.read<AppState>().signOut();
    nav.popUntil((r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    return _Page('Account & Profile', [
      const SizedBox(height: 8),
      Center(
        child: GestureDetector(
          onTap: _photo,
          child: Stack(children: [
            CircleAvatar(
              radius: 48,
              backgroundImage: s.avatarUrl == null ? null : NetworkImage(s.avatarUrl!),
              child: s.avatarUrl == null ? const Icon(Icons.person, size: 44) : null,
            ),
            Positioned(
              right: 0,
              bottom: 0,
              child: CircleAvatar(radius: 16, backgroundColor: DT.accent, child: const Icon(Icons.camera_alt, size: 16, color: Colors.white)),
            ),
          ]),
        ),
      ),
      const SizedBox(height: 20),
      TextField(controller: _name, decoration: const InputDecoration(labelText: 'Display name')),
      const SizedBox(height: 10),
      Align(alignment: Alignment.centerRight, child: FilledButton(onPressed: _saveName, style: FilledButton.styleFrom(backgroundColor: DT.accent), child: const Text('Save name'))),
      const SizedBox(height: 10),
      ListTile(leading: const Icon(Icons.email_outlined), title: const Text('Email'), subtitle: Text(s.email)),
      ListTile(leading: const Icon(Icons.key_outlined), title: const Text('Change password'), trailing: const Icon(Icons.chevron_right), onTap: _password),
      ListTile(leading: const Icon(Icons.logout, color: Colors.redAccent), title: const Text('Sign out', style: TextStyle(color: Colors.redAccent)), onTap: _signOut),
    ]);
  }
}

// ───────────────────────── appearance ─────────────────────────
class AppearancePage extends StatelessWidget {
  const AppearancePage({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final mode = Prefs.i.themeMode;
    Future<void> pick(String m) async {
      final dark = m == 'dark' || (m == 'system' && WidgetsBinding.instance.platformDispatcher.platformBrightness == Brightness.dark);
      await s.setDark(dark);
      Prefs.i.setThemeMode(m);
    }

    return _Page('Appearance', [
      _choice(Icons.brightness_auto, 'System theme', mode == 'system', () => pick('system'), sub: 'Follows your phone when the app starts'),
      _choice(Icons.light_mode_outlined, 'Light mode', mode == 'light', () => pick('light')),
      _choice(Icons.dark_mode_outlined, 'Dark mode', mode == 'dark', () => pick('dark')),
    ]);
  }
}

// ───────────────────────── notifications ─────────────────────────
class NotificationsPage extends StatelessWidget {
  const NotificationsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final pr = Prefs.i;
    final tm = pr.defaultTaskMinutes;
    return _Page('Notifications & Reminders', [
      SwitchListTile(
        title: const Text('Reminders'),
        subtitle: const Text('Master switch for all phone alerts'),
        value: s.reminders,
        activeColor: DT.accent,
        onChanged: s.setReminders,
      ),
      _section(context, 'Default alert style for new events'),
      _chips<String>([MapEntry('Message only', 'notify'), MapEntry('Message + Call', 'both'), MapEntry('Call only', 'call')], pr.defaultAlert, pr.setDefaultAlert),
      _section(context, 'Default reminder time for new events'),
      _chips<int?>(<MapEntry<String, int?>>[MapEntry('Off', null), MapEntry('At time', 0), MapEntry('10 min', 10), MapEntry('1 hour', 60), MapEntry('1 day', 1440)], pr.defaultRemind, pr.setDefaultRemind),
      _section(context, 'Snooze length (call alert)'),
      _chips<int>([for (final m in [5, 10, 15, 30]) MapEntry('$m min', m)], pr.snoozeMinutes, pr.setSnooze),
      _section(context, 'Reminder time for tasks without a time'),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.schedule),
        title: Text(TimeOfDay(hour: tm ~/ 60, minute: tm % 60).format(context)),
        trailing: const Icon(Icons.chevron_right),
        onTap: () async {
          final t = await showTimePicker(context: context, initialTime: TimeOfDay(hour: tm ~/ 60, minute: tm % 60));
          if (t != null) pr.setDefaultTaskMinutes(t.hour * 60 + t.minute);
        },
      ),
      _section(context, 'Test and permissions'),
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
        leading: const Icon(Icons.volume_up_outlined, color: DT.accent),
        title: const Text('Sound & vibration'),
        subtitle: const Text('Where to change them in Android'),
        onTap: () => _textDialog(context, 'Sound & vibration', 'Open Android Settings > Apps > DayTim > Notifications. There you can change the sound and vibration for Reminders and Call alerts.'),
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
    ]);
  }
}

// ───────────────────────── calendar preferences ─────────────────────────
class CalendarPrefsPage extends StatelessWidget {
  const CalendarPrefsPage({super.key});
  @override
  Widget build(BuildContext context) {
    context.watch<AppState>();
    final pr = Prefs.i;
    final now = DateTime.now();
    return _Page('Calendar Preferences', [
      _section(context, 'Time format'),
      _chips<bool>([MapEntry('12-hour (${DateTime(2000, 1, 1, 15, 30).hour > 12 ? "3:30 PM" : ""})', false), MapEntry('24-hour (15:30)', true)], pr.use24h, pr.setUse24h),
      _section(context, 'Date format'),
      _chips<String>([
        for (final f in ['dd/MM/yyyy', 'MM/dd/yyyy', 'yyyy-MM-dd']) MapEntry(_example(f, now), f),
      ], pr.dateFormat, pr.setDateFormat),
    ]);
  }

  static String _example(String f, DateTime d) {
    final dd = d.day.toString().padLeft(2, '0'), mm = d.month.toString().padLeft(2, '0');
    if (f == 'dd/MM/yyyy') return '$dd/$mm/${d.year}';
    if (f == 'MM/dd/yyyy') return '$mm/$dd/${d.year}';
    return '${d.year}-$mm-$dd';
  }
}

// ───────────────────────── data & backup ─────────────────────────
class DataPage extends StatelessWidget {
  const DataPage({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.read<AppState>();
    return _Page('Data & Backup', [
      ListTile(
        leading: const Icon(Icons.upload_outlined, color: DT.accent),
        title: const Text('Export data (backup)'),
        subtitle: const Text('Copies all your data as text. Paste it into a note or email to keep it.'),
        onTap: () async {
          try {
            final json = await BackupService.export();
            await Clipboard.setData(ClipboardData(text: json));
            if (context.mounted) _snack(context, 'Backup copied. Paste it somewhere safe.');
          } catch (e) {
            if (context.mounted) _snack(context, 'Export failed: $e');
          }
        },
      ),
      ListTile(
        leading: const Icon(Icons.download_outlined, color: DT.accent),
        title: const Text('Import data (restore)'),
        subtitle: const Text('Reads a backup you copied to the clipboard'),
        onTap: () async {
          final yes = await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('Import from clipboard?'),
              content: const Text('Items from the backup are added to your current data. Importing the same backup twice creates duplicates.'),
              actions: [
                TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Import')),
              ],
            ),
          );
          if (yes != true) return;
          try {
            final clip = await Clipboard.getData(Clipboard.kTextPlain);
            final n = await BackupService.importJson(clip?.text ?? '');
            await s.load();
            if (context.mounted) _snack(context, 'Imported $n items');
          } catch (e) {
            if (context.mounted) _snack(context, 'Import failed: $e');
          }
        },
      ),
      ListTile(
        leading: const Icon(Icons.delete_forever_outlined, color: Colors.redAccent),
        title: const Text('Delete all my data', style: TextStyle(color: Colors.redAccent)),
        subtitle: const Text('Removes every event, task, habit and countdown'),
        onTap: () async {
          if (!await confirmDelete(context, 'ALL your data')) return;
          try {
            await BackupService.deleteAll();
            await s.load();
            if (context.mounted) _snack(context, 'All data deleted');
          } catch (e) {
            if (context.mounted) _snack(context, 'Delete failed: $e');
          }
        },
      ),
    ]);
  }
}

// ───────────────────────── privacy & security ─────────────────────────
class PrivacyPage extends StatelessWidget {
  const PrivacyPage({super.key});
  @override
  Widget build(BuildContext context) {
    context.watch<AppState>();
    final pr = Prefs.i;
    return _Page('Privacy & Security', [
      SwitchListTile(
        title: const Text('App lock'),
        subtitle: const Text('Ask for fingerprint, face or phone PIN when you open the app or return after 30 seconds'),
        value: pr.appLock,
        activeColor: DT.accent,
        onChanged: (v) async {
          final r = await authenticateUser(v ? 'Confirm to turn on app lock' : 'Confirm to turn off app lock');
          if (!context.mounted) return;
          if (r == null) {
            _snack(context, 'Set a screen lock (PIN, pattern or fingerprint) in Android settings first');
          } else if (r) {
            pr.setAppLock(v);
          } else {
            _snack(context, 'Authentication failed');
          }
        },
      ),
      ListTile(
        leading: const Icon(Icons.privacy_tip_outlined),
        title: const Text('How your data is stored'),
        onTap: () => _textDialog(context, 'Your data', 'Your events, tasks, habits and countdowns are stored in your own DayTim account on Supabase. Row-level security means only you can read or change your rows. Settings such as theme and alert style are stored on this phone only. You can export or delete everything under Data & Backup.'),
      ),
    ]);
  }
}

// ───────────────────────── language & region ─────────────────────────
class LanguagePage extends StatelessWidget {
  const LanguagePage({super.key});
  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final o = now.timeZoneOffset;
    final off = 'UTC${o.isNegative ? '-' : '+'}${o.inHours.abs().toString().padLeft(2, '0')}:${(o.inMinutes.abs() % 60).toString().padLeft(2, '0')}';
    return _Page('Language & Region', [
      _section(context, 'App language'),
      _choice(Icons.language, 'English', true, () {}),
      for (final l in ['Tamil', 'Hindi', 'Spanish', 'French'])
        ListTile(leading: const Icon(Icons.language), title: Text(l), subtitle: const Text('Coming soon'), enabled: false),
      _section(context, 'Region'),
      ListTile(leading: const Icon(Icons.public), title: const Text('Time zone'), subtitle: Text('${now.timeZoneName} ($off), set by your phone')),
      ListTile(
        leading: const Icon(Icons.calendar_month_outlined),
        title: const Text('Date & time format'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CalendarPrefsPage())),
      ),
    ]);
  }
}

// ───────────────────────── help & support ─────────────────────────
class HelpPage extends StatelessWidget {
  const HelpPage({super.key});

  static const _faqs = <List<String>>[
    ['Why did my reminder not arrive?', 'Open Settings > Notifications & Reminders > Check reminder permissions and allow everything. Then set DayTim battery use to Unrestricted in Android settings. On Xiaomi, Oppo, Vivo and Realme phones also turn on Autostart.'],
    ['Why does the call alert show only a banner?', 'The full-screen call appears only when the phone is locked or the screen is off. Allow "Full-screen call alerts" and turn on Show on lock screen for DayTim in Android settings.'],
    ['How do I edit or delete something?', 'Tap any event, task, habit or countdown to edit it. Use the bin icon to delete; you will be asked to confirm.'],
    ['How do repeating events work?', 'When you create an event, choose Repeat: daily, weekly, monthly or yearly. It then shows on every matching day in the calendar.'],
    ['How do I back up my data?', 'Go to Settings > Data & Backup > Export data, then paste the copied text into a note or email. To restore, copy it again and tap Import data.'],
  ];

  @override
  Widget build(BuildContext context) {
    final email = context.read<AppState>().email;
    return _Page('Help & Support', [
      _section(context, 'Frequently asked questions'),
      for (final f in _faqs) ExpansionTile(title: Text(f[0]), childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14), children: [Text(f[1])]),
      _section(context, 'Get help'),
      ListTile(
        leading: const Icon(Icons.mail_outline, color: DT.accent),
        title: const Text('Contact support'),
        subtitle: const Text(supportEmail),
        onTap: () => _mail(context, 'DayTim support', 'Hi,\n\n'),
      ),
      ListTile(
        leading: const Icon(Icons.bug_report_outlined, color: DT.accent),
        title: const Text('Report a problem'),
        subtitle: const Text('Opens an email with your app details filled in'),
        onTap: () => _mail(context, 'DayTim problem report', 'Describe the problem:\n\n\n---\nApp version: $appVersion\nAccount: $email\nTime zone: ${DateTime.now().timeZoneName}\n'),
      ),
      ListTile(
        leading: const Icon(Icons.settings_applications_outlined, color: DT.accent),
        title: const Text('Open app settings'),
        subtitle: const Text('Where to find permissions and battery settings'),
        onTap: () => _textDialog(context, 'App settings', 'Open Android Settings > Apps > DayTim. There you can check Permissions, set Battery to Unrestricted, and turn on Autostart.'),
      ),
    ]);
  }
}

// ───────────────────────── about ─────────────────────────
class AboutPage extends StatelessWidget {
  const AboutPage({super.key});
  @override
  Widget build(BuildContext context) {
    return _Page('About DayTim', [
      const ListTile(leading: Icon(Icons.calendar_month, color: DT.accent), title: Text('DayTim'), subtitle: Text('Version $appVersion')),
      const Padding(
        padding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: Text('A smart and beautiful calendar app to manage events, tasks, habits, reminders and important moments in one place.'),
      ),
      const SizedBox(height: 8),
      ListTile(
        leading: const Icon(Icons.description_outlined),
        title: const Text('Terms of use'),
        onTap: () => _textDialog(context, 'Terms of use', 'DayTim is provided as is, without warranty. Reminders depend on your phone allowing notifications and background alarms, so do not rely on them alone for critical events. You are responsible for the content you store.'),
      ),
      ListTile(
        leading: const Icon(Icons.privacy_tip_outlined),
        title: const Text('Privacy policy'),
        onTap: () => _textDialog(context, 'Privacy policy', 'DayTim stores your email, display name, profile photo, events, tasks, habits and countdowns in your private Supabase account. Only you can access them. Nothing is sold or shared. You can export or delete all your data in Settings > Data & Backup.'),
      ),
      ListTile(
        leading: const Icon(Icons.article_outlined),
        title: const Text('Open-source licenses'),
        onTap: () => showLicensePage(context: context, applicationName: 'DayTim', applicationVersion: appVersion),
      ),
      ListTile(
        leading: const Icon(Icons.code),
        title: const Text('Source code on GitHub'),
        onTap: () async {
          try {
            await launchUrl(Uri.parse('https://github.com/sanjayramkumarm-ai/daytim'), mode: LaunchMode.externalApplication);
          } catch (_) {
            if (context.mounted) _snack(context, 'Could not open the link');
          }
        },
      ),
    ]);
  }
}