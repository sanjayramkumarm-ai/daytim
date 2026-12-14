import 'package:daytim/widgets/motion5.dart';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../state/app_state.dart';
import '../state/progress.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'progress_screen.dart';
import 'settings_screen.dart';
import 'shared_calendars_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  Future<void> _pickAvatar() async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 800, imageQuality: 85);
    if (x == null || !mounted) return;
    await context.read<AppState>().uploadAvatar(File(x.path));
  }

  void _zoomAvatar() {
    final url = context.read<AppState>().avatarUrl;
    if (url == null) {
      _pickAvatar();
      return;
    }
    Navigator.push(context, MaterialPageRoute(builder: (_) => _AvatarViewer(url: url, onChange: _pickAvatar)));
  }

  Future<void> _signOut() async {
    final s = context.read<AppState>();
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sign out?'),
        content: const Text('You can sign back in any time with your email and password.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Sign out')),
        ],
      ),
    );
    if (yes == true) await s.signOut();
  }

  Widget _stat(BuildContext context, String big, String label) {
    final p = Palette.of(context);
    return Expanded(
      child: Column(children: [
        Text(big, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
        const SizedBox(height: 2),
        Text(label, style: TextStyle(color: p.muted, fontSize: 12)),
      ]),
    );
  }

  Widget _row(BuildContext context, IconData icon, String title, String sub, Widget page, {bool last = false}) {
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

  Widget _group(BuildContext context, List<Widget> children) {
    final p = Palette.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(color: p.card, border: Border.all(color: p.border), borderRadius: BorderRadius.circular(20)),
      child: Column(children: children),
    );
  }

  Widget _title(BuildContext context, String t) {
    final p = Palette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 6, 6, 8),
      child: Text(t.toUpperCase(), style: TextStyle(color: p.muted, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final p = Palette.of(context);
    final st = Progress.stats(s);
    final name = s.name.toString().trim();
    final initial = name.isNotEmpty ? name[0].toUpperCase() : (s.email.isEmpty ? 'D' : s.email[0].toUpperCase());

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const PageHeader('Profile', 'Your DayTim space'),
      Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.fromLTRB(18, 22, 18, 16),
        decoration: BoxDecoration(color: p.card, border: Border.all(color: p.border), borderRadius: BorderRadius.circular(24)),
        child: Column(children: [
          GestureDetector(
            onTap: _zoomAvatar,
            child: Stack(alignment: Alignment.bottomRight, children: [
              Hero(tag: 'avatar', child: CircleAvatar(radius: 46,
                backgroundColor: DT.accent,
                backgroundImage: s.avatarUrl == null ? null : NetworkImage(s.avatarUrl!),
                child: s.avatarUrl == null ? Text(initial, style: const TextStyle(fontSize: 34, color: Colors.white, fontWeight: FontWeight.w800)) : null,
              )),
              CircleAvatar(
                radius: 15,
                backgroundColor: p.card,
                child: const Icon(Icons.camera_alt, size: 16, color: DT.accent),
              ),
            ]),
          ),
          const SizedBox(height: 14),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Flexible(
              child: Text(name.isEmpty ? 'Add your name' : name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
            ),
            IconButton(
              tooltip: 'Edit profile',
              visualDensity: VisualDensity.compact,
              icon: Icon(Icons.edit_outlined, size: 18, color: p.muted),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AccountPage())),
            ),
          ]),
          Text(s.email, style: TextStyle(color: p.muted)),
          const SizedBox(height: 18),
          Divider(height: 1, color: p.border),
          const SizedBox(height: 14),
          Row(children: [
            _stat(context, '${st.streak}', 'Day streak'),
            _stat(context, 'Lv ${st.level}', '${st.xp} XP'),
            _stat(context, '${s.habits.length}', 'Habits'),
          ]),
        ]),
      ),
      _title(context, 'Activity'),
      _group(context, [
        _row(context, Icons.emoji_events_outlined, 'Progress', 'Streak, XP, badges, mood, weekly report', const ProgressScreen()),
        _row(context, Icons.groups_outlined, 'Shared calendars', 'Share with family and friends', const SharedCalendarsScreen(), last: true),
      ]),
      _title(context, 'Preferences'),
      _group(context, [
        _row(context, Icons.auto_awesome_outlined, 'Motion', 'Speed, intensity, transition style', const MotionSettingsPage()),
        _row(context, Icons.settings_outlined, 'Settings', 'Appearance, reminders, backup, privacy', const SettingsScreen(), last: true),
      ]),
      const SizedBox(height: 4),
      SizedBox(
        width: double.infinity,
        height: 52,
        child: OutlinedButton.icon(
          onPressed: _signOut,
          icon: const Icon(Icons.logout),
          label: const Text('Sign out', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          style: OutlinedButton.styleFrom(foregroundColor: Colors.redAccent, side: BorderSide(color: Colors.redAccent.withOpacity(.5)), shape: const StadiumBorder()),
        ),
      ),
      const SizedBox(height: 20),
    ]);
  }
}


class _AvatarViewer extends StatelessWidget {
  final String url;
  final VoidCallback onChange;
  const _AvatarViewer({required this.url, required this.onChange});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          TextButton.icon(
            onPressed: () {
              Navigator.pop(context);
              onChange();
            },
            icon: const Icon(Icons.camera_alt, color: DT.accent),
            label: const Text('Change photo', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => Navigator.pop(context),
        child: Center(
          child: Hero(
            tag: 'avatar',
            child: ClipOval(child: Image.network(url, width: 300, height: 300, fit: BoxFit.cover)),
          ),
        ),
      ),
    );
  }
}