import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../services/voice_service.dart';
import '../state/app_state.dart';
import '../state/habit_stats.dart';
import '../state/prefs.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/create_sheet.dart';

class HabitDetailScreen extends StatelessWidget {
  final String habitId;
  const HabitDetailScreen({super.key, required this.habitId});

  String _time(int m) => Prefs.i.timeFmt.format(DateTime(2000, 1, 1, m ~/ 60, m % 60));

  String _voiceText(Habit h) {
    if (h.voiceMode == 'tts') return 'DayTim speaks the habit name';
    if (h.voiceMode == 'rec') return h.voiceFile == null ? 'My recording (none saved)' : 'My recording';
    return 'Off (notification only)';
  }

  Widget _row(BuildContext context, IconData icon, String label, Widget value, {VoidCallback? onTap}) {
    final p = Palette.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, color: DT.accent),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: TextStyle(color: p.muted, fontSize: 13)),
              const SizedBox(height: 2),
              value,
            ]),
          ),
          if (onTap != null) Icon(Icons.chevron_right, color: p.muted),
        ]),
      ),
    );
  }

  Widget _dayDots(BuildContext context, Habit h) {
    final p = Palette.of(context);
    const names = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(children: [
        for (var d = 1; d <= 7; d++)
          Container(
            width: 30,
            height: 30,
            margin: const EdgeInsets.only(right: 6),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: h.days.contains(d) ? DT.accent : null,
              border: Border.all(color: h.days.contains(d) ? DT.accent : p.border),
            ),
            child: Text(names[d - 1], style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: h.days.contains(d) ? Colors.white : p.muted)),
          ),
      ]),
    );
  }

  Widget _mini(BuildContext context, String big, String label) {
    final p = Palette.of(context);
    return Expanded(
      child: Column(children: [
        Text(big, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
        const SizedBox(height: 2),
        Text(label, textAlign: TextAlign.center, style: TextStyle(color: p.muted, fontSize: 12)),
      ]),
    );
  }

  Widget _history(BuildContext context, AppState s, Habit h) {
    final p = Palette.of(context);
    final today = dateOnly(DateTime.now());
    final monday = today.subtract(Duration(days: today.weekday - 1));
    final start = monday.subtract(const Duration(days: 28));
    const labels = 'MTWTFSS';

    Widget cell(DateTime d) {
      if (d.isAfter(today)) return const SizedBox(width: 38, height: 38);
      final done = s.habitDone(h.id, d);
      final missed = !done && h.scheduledOn(d) && !sameDay(d, today);
      Color? bg;
      var border = p.border;
      Widget child = Text('${d.day}', style: TextStyle(fontSize: 12, color: p.muted));
      if (done) {
        bg = DT.accent;
        border = DT.accent;
        child = const Icon(Icons.check, size: 18, color: Colors.white);
      } else if (missed) {
        border = Colors.redAccent.withOpacity(.55);
        child = Text('${d.day}', style: const TextStyle(fontSize: 12, color: Colors.redAccent));
      }
      return Container(
        width: 38,
        height: 38,
        alignment: Alignment.center,
        decoration: BoxDecoration(shape: BoxShape.circle, color: bg, border: Border.all(color: border)),
        child: child,
      );
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        for (var i = 0; i < 7; i++) SizedBox(width: 38, child: Center(child: Text(labels[i], style: TextStyle(color: p.muted, fontSize: 12)))),
      ]),
      const SizedBox(height: 8),
      for (var w = 0; w < 5; w++)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            for (var d = 0; d < 7; d++) cell(start.add(Duration(days: w * 7 + d))),
          ]),
        ),
      const SizedBox(height: 4),
      Text('Orange tick = done  \u00b7  red = missed  \u00b7  grey = not scheduled', style: TextStyle(color: p.muted, fontSize: 12)),
    ]);
  }

  Future<void> _voiceDialog(BuildContext context, AppState s, Habit h) async {
    final res = await showDialog<Map<String, String?>>(context: context, builder: (_) => _VoiceDialog(habit: h));
    if (res == null) return;
    await s.patchHabit(h.id, {'voice_mode': res['mode'], 'voice_file': res['file']});
    if (h.voiceFile != null && h.voiceFile != res['file']) VoiceService.deleteFile(h.voiceFile);
  }

  Future<void> _delete(BuildContext context, AppState s, Habit h) async {
    if (!await confirmDelete(context, 'this habit')) return;
    if (!context.mounted) return;
    Navigator.of(context).pop();
    await s.deleteHabit(h.id);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final p = Palette.of(context);
    Habit? h;
    for (final x in s.habits) {
      if (x.id == habitId) h = x;
    }
    if (h == null) {
      return Scaffold(appBar: AppBar(), body: const Center(child: Text('This habit is no longer available')));
    }
    final habit = h;
    final today = dateOnly(DateTime.now());
    final dueToday = habit.scheduledOn(today);
    final doneToday = dueToday && s.habitDone(habit.id, today);
    final st = habitStat(s, habit);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Habit'),
        actions: [IconButton(tooltip: 'Edit', icon: const Icon(Icons.edit_outlined), onPressed: () => showCreateSheet(context, editing: habit))],
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
        DTCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(color: DT.accent.withOpacity(.15), shape: BoxShape.circle),
                child: const Icon(Icons.local_fire_department_outlined, color: DT.accent),
              ),
              const SizedBox(width: 14),
              Expanded(child: Text(habit.title, style: serif(context, size: 26))),
            ]),
            if (habit.description.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(habit.description, style: TextStyle(color: p.muted, fontSize: 15)),
            ],
            const SizedBox(height: 16),
            if (habit.paused)
              Text('Paused \u2013 reminders are off. Tap Resume below to start again.', style: TextStyle(color: p.muted))
            else if (!dueToday)
              Text('Not scheduled today', style: TextStyle(color: p.muted))
            else
              SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton.icon(
                  onPressed: () => s.toggleHabit(habit),
                  style: FilledButton.styleFrom(backgroundColor: doneToday ? Colors.green : DT.accent, foregroundColor: Colors.white, shape: const StadiumBorder()),
                  icon: Icon(doneToday ? Icons.check_circle : Icons.radio_button_unchecked),
                  label: Text(doneToday ? 'Done today (tap to undo)' : 'Mark as done today', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                ),
              ),
          ]),
        ),
        DTCard(
          child: Column(children: [
            _row(context, Icons.alarm, 'Reminder time', Text(habit.remindTime == null ? 'No reminder' : _time(habit.remindTime!), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600))),
            Divider(height: 1, color: p.border),
            _row(context, Icons.repeat, 'Repeat', Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(habit.repeatLabel, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
              _dayDots(context, habit),
            ])),
            Divider(height: 1, color: p.border),
            _row(context, Icons.record_voice_over_outlined, 'Voice reminder', Text(_voiceText(habit), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)), onTap: () => _voiceDialog(context, s, habit)),
          ]),
        ),
        DTCard(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(children: [
              _mini(context, '${st.streak}', 'Streak \u{1F525}'),
              _mini(context, '${st.best}', 'Best streak'),
              _mini(context, '${st.total}', 'Check-ins'),
              _mini(context, '${st.rate}%', '30-day rate'),
            ]),
          ),
        ),
        DTCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Completion history', style: serif(context, size: 22)),
            const SizedBox(height: 12),
            _history(context, s, habit),
          ]),
        ),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => showCreateSheet(context, editing: habit),
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: const Text('Edit'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () async {
                await s.patchHabit(habit.id, {'paused': !habit.paused});
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(habit.paused ? 'Habit resumed' : 'Habit paused. Reminders are off.')));
                }
              },
              icon: Icon(habit.paused ? Icons.play_arrow : Icons.pause, size: 18),
              label: Text(habit.paused ? 'Resume' : 'Pause'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => _delete(context, s, habit),
              style: OutlinedButton.styleFrom(foregroundColor: Colors.redAccent),
              icon: const Icon(Icons.delete_outline, size: 18),
              label: const Text('Delete'),
            ),
          ),
        ]),
        const SizedBox(height: 10),
        Text('Pause stops reminders and takes the habit out of today\'s list. Your history is kept.', style: TextStyle(color: p.muted, fontSize: 12)),
      ]),
    );
  }
}

class _VoiceDialog extends StatefulWidget {
  final Habit habit;
  const _VoiceDialog({required this.habit});
  @override
  State<_VoiceDialog> createState() => _VoiceDialogState();
}

class _VoiceDialogState extends State<_VoiceDialog> {
  late String _mode = widget.habit.voiceMode;
  late String? _file = widget.habit.voiceFile;
  bool _recording = false;
  String? _err;

  static String _lower(String s) => s.isEmpty ? s : s[0].toLowerCase() + s.substring(1);
  String get _speech => "It's time to ${_lower(widget.habit.title)} now!";
  bool get _isNew => _file != null && _file != widget.habit.voiceFile;

  @override
  void dispose() {
    VoiceService.stop();
    super.dispose();
  }

  Future<void> _start() async {
    final old = _isNew ? _file : null;
    final path = await VoiceService.startRecording();
    if (!mounted) return;
    if (path == null) {
      setState(() => _err = 'Allow the microphone to record your voice');
      return;
    }
    if (old != null) VoiceService.deleteFile(old);
    setState(() {
      _recording = true;
      _file = path;
      _err = null;
    });
  }

  Future<void> _stop() async {
    final path = await VoiceService.stopRecording();
    if (!mounted) return;
    setState(() {
      _recording = false;
      if (path != null) _file = path;
    });
  }

  Future<void> _save() async {
    if (_recording) await _stop();
    if (_mode == 'rec' && _file == null) {
      setState(() => _err = 'Record your voice first');
      return;
    }
    if (_mode != 'rec' && _isNew) {
      await VoiceService.deleteFile(_file);
      _file = null;
    }
    if (!mounted) return;
    Navigator.pop(context, <String, String?>{'mode': _mode, 'file': _mode == 'rec' ? _file : null});
  }

  Future<void> _cancel() async {
    if (_recording) await VoiceService.stopRecording();
    if (_isNew) await VoiceService.deleteFile(_file);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final hasFile = _file != null && !_recording;
    return AlertDialog(
      title: const Text('Voice reminder'),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(spacing: 8, children: [
            for (final e in const {'none': 'Off', 'tts': 'DayTim speaks', 'rec': 'My recording'}.entries)
              ChoiceChip(
                label: Text(e.value),
                selected: _mode == e.key,
                showCheckmark: false,
                selectedColor: DT.accent.withOpacity(.2),
                onSelected: (_) => setState(() => _mode = e.key),
              ),
          ]),
          const SizedBox(height: 12),
          if (_mode == 'none') Text('Only a normal notification at the reminder time.', style: TextStyle(color: p.muted)),
          if (_mode == 'tts') ...[
            Text('At the reminder time DAYTIM calls. When you answer it says: "$_speech" and the habit is ticked.', style: TextStyle(color: p.muted)),
            TextButton.icon(onPressed: () => VoiceService.speak(_speech), icon: const Icon(Icons.volume_up_outlined), label: const Text('Hear it')),
          ],
          if (_mode == 'rec') ...[
            Text('Record your own voice. It plays when you answer the call, then the habit is ticked.', style: TextStyle(color: p.muted)),
            const SizedBox(height: 8),
            Row(children: [
              if (_recording)
                FilledButton.icon(
                  onPressed: _stop,
                  style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
                  icon: const Icon(Icons.stop),
                  label: const Text('Stop'),
                )
              else
                OutlinedButton.icon(onPressed: _start, icon: const Icon(Icons.mic), label: Text(hasFile ? 'Record again' : 'Record')),
              if (hasFile) IconButton(tooltip: 'Play', icon: const Icon(Icons.play_circle_outline), onPressed: () => VoiceService.playFile(_file!)),
            ]),
            if (_recording) const Padding(padding: EdgeInsets.only(top: 6), child: Text('Recording... speak now', style: TextStyle(color: Colors.redAccent))),
          ],
          if (_mode != 'none' && widget.habit.remindTime == null)
            Padding(padding: const EdgeInsets.only(top: 8), child: Text('Set a reminder time (Edit) so the call knows when to ring.', style: TextStyle(color: p.muted, fontSize: 12))),
          if (_err != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_err!, style: const TextStyle(color: Colors.redAccent))),
        ]),
      ),
      actions: [
        TextButton(onPressed: _cancel, child: const Text('Cancel')),
        TextButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}