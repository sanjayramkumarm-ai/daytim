import 'package:daytim/widgets/motion3.dart';
import 'package:daytim/services/voice_service.dart';
import 'package:daytim/state/prefs.dart';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme.dart';

Future<void> showCreateSheet(BuildContext context, {int initial = 0, Object? editing}) {
  final p = Palette.of(context);
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: p.card,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (_) => ChangeNotifierProvider.value(
      value: context.read<AppState>(),
      child: _CreateSheet(initial: initial, editing: editing),
    ),
  );
}

class _CreateSheet extends StatefulWidget {
  final int initial;
  final Object? editing;
  const _CreateSheet({required this.initial, this.editing});
  @override
  State<_CreateSheet> createState() => _CreateSheetState();
}

class _CreateSheetState extends State<_CreateSheet> {
  int _tab = 0;
  final _title = TextEditingController();
  final _notes = TextEditingController();
  DateTime _date = DateTime.now();
  TimeOfDay _time = const TimeOfDay(hour: 9, minute: 0);
  Color _color = DT.accent;
  String _priority = 'medium';
  bool _yearly = false;
  bool _hasDue = true;
  TimeOfDay? _dueTime;
  String _voiceMode = 'tts';
  String? _voiceFile;
  String? _origVoice;
  Set<int> _habitDays = {1, 2, 3, 4, 5, 6, 7};
  bool _habitCustom = false;
  TimeOfDay? _habitTime;
  bool _recording = false;
  String _repeat = 'none';
  int? _remind = Prefs.i.defaultRemind;
  String _alert = Prefs.i.defaultAlert;
  File? _image;
  String? _existingImage;
  bool _saving = false;

  static const _tabs = ['Event', 'Task', 'Habit', 'Countdown'];
  static const _remindOptions = <String, int?>{
    'Off': null,
    'At time': 0,
    '10 min': 10,
    '1 hour': 60,
    '1 day': 1440,
  };

  bool get _editing => widget.editing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.editing;
    if (e is EventItem) {
      _tab = 0;
      _title.text = e.title;
      _notes.text = e.notes;
      _date = e.startsAt;
      _time = TimeOfDay.fromDateTime(e.startsAt);
      _color = Color(e.color);
      _repeat = e.repeatRule;
      _remind = e.remindMinutes;
      _alert = e.alertType;
      _existingImage = e.imageUrl;
    } else if (e is TaskItem) {
      _tab = 1;
      _title.text = e.title;
      _priority = e.priority;
      _voiceMode = e.voiceMode;
      _voiceFile = e.voiceFile;
      _origVoice = e.voiceFile;
      _hasDue = e.due != null;
      if (e.due != null) _date = e.due!;
      if (e.dueMinutes != null) _dueTime = TimeOfDay(hour: e.dueMinutes! ~/ 60, minute: e.dueMinutes! % 60);
    } else if (e is Habit) {
      _tab = 2;
      _title.text = e.title;
      _notes.text = e.description;
      _habitDays = e.days.toSet();
      if (e.remindTime != null) _habitTime = TimeOfDay(hour: e.remindTime! ~/ 60, minute: e.remindTime! % 60);
    } else if (e is Countdown) {
      _tab = 3;
      _title.text = e.title;
      _notes.text = e.note;
      _date = e.date;
      _yearly = e.repeatYearly;
    } else {
      _tab = widget.initial;
    }
  }

  @override
  void dispose() {
    VoiceService.stop();
    super.dispose();
  }

  Future<void> _startRec() async {
    final path = await VoiceService.startRecording();
    if (!mounted) return;
    if (path == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Allow the microphone to record your voice')));
      return;
    }
    setState(() {
      _recording = true;
      _voiceFile = path;
    });
  }

  Future<void> _stopRec() async {
    final path = await VoiceService.stopRecording();
    if (!mounted) return;
    setState(() {
      _recording = false;
      if (path != null) _voiceFile = path;
    });
  }

  List<Widget> _voiceSection() {
    final p = Palette.of(context);
    final hasFile = _voiceFile != null && !_recording;
    return [
      _label('Voice call alert'),
      _chips<String>([MapEntry('DayTim speaks', 'tts'), MapEntry('My recording', 'rec')], _voiceMode, (v) => _voiceMode = v),
      const SizedBox(height: 8),
      if (_voiceMode == 'tts') ...[
        Text('When you answer the call, DayTim says: "It\'s time to ${_title.text.trim().isEmpty ? 'do your task' : _title.text.trim().toLowerCase()} now!"', style: TextStyle(color: p.muted)),
        TextButton.icon(
          onPressed: () => VoiceService.speak("It's time to ${_title.text.trim().isEmpty ? 'do your task' : _title.text.trim().toLowerCase()} now!"),
          icon: const Icon(Icons.volume_up_outlined),
          label: const Text('Hear it'),
        ),
      ] else ...[
        Text('Record your own voice, for example: "Hey! It\'s time to drink water now." It plays when you answer the call.', style: TextStyle(color: p.muted)),
        const SizedBox(height: 8),
        Row(children: [
          if (_recording)
            FilledButton.icon(
              onPressed: _stopRec,
              style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
              icon: const Icon(Icons.stop),
              label: const Text('Stop recording'),
            )
          else
            OutlinedButton.icon(
              onPressed: _startRec,
              icon: const Icon(Icons.mic),
              label: Text(hasFile ? 'Record again' : 'Record voice'),
            ),
          if (hasFile) ...[
            IconButton(tooltip: 'Play', icon: const Icon(Icons.play_circle_outline), onPressed: () => VoiceService.playFile(_voiceFile!)),
            IconButton(
              tooltip: 'Delete recording',
              icon: const Icon(Icons.delete_outline),
              onPressed: () {
                if (_voiceFile != _origVoice) VoiceService.deleteFile(_voiceFile);
                setState(() => _voiceFile = null);
              },
            ),
          ],
        ]),
        if (_recording) const Padding(padding: EdgeInsets.only(top: 4), child: Text('Recording... speak now', style: TextStyle(color: Colors.redAccent))),
      ],
    ];
  }

  Future<void> _pickHabitTime() async {
    final t = await showTimePicker(context: context, initialTime: _habitTime ?? const TimeOfDay(hour: 10, minute: 0));
    if (t != null) setState(() => _habitTime = t);
  }

  List<Widget> _habitSection() {
    final p = Palette.of(context);
    const names = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    final all = _habitDays.length == 7;
    final weekdays = _habitDays.length == 5 && !_habitDays.contains(6) && !_habitDays.contains(7);
    final preset = _habitCustom ? 'custom' : (all ? 'daily' : (weekdays ? 'weekdays' : 'custom'));
    return [
      const SizedBox(height: 12),
      TextField(controller: _notes, maxLines: 2, decoration: const InputDecoration(labelText: 'Description (optional)', hintText: 'e.g. Drink one glass of water')),
      _label('Repeat'),
      _chips<String>([MapEntry('Daily', 'daily'), MapEntry('Mon\u2013Fri', 'weekdays'), MapEntry('Custom days', 'custom')], preset, (v) {
        if (v == 'daily') {
          _habitCustom = false;
          _habitDays = {1, 2, 3, 4, 5, 6, 7};
        } else if (v == 'weekdays') {
          _habitCustom = false;
          _habitDays = {1, 2, 3, 4, 5};
        } else {
          _habitCustom = true;
        }
      }),
      const SizedBox(height: 12),
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        for (var d = 1; d <= 7; d++)
          GestureDetector(
            onTap: () => setState(() {
              _habitCustom = true;
              if (_habitDays.contains(d)) {
                if (_habitDays.length > 1) _habitDays.remove(d);
              } else {
                _habitDays.add(d);
              }
            }),
            child: Container(
              width: 38,
              height: 38,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _habitDays.contains(d) ? DT.accent : null,
                border: Border.all(color: _habitDays.contains(d) ? DT.accent : p.border),
              ),
              child: Text(names[d - 1], style: TextStyle(fontWeight: FontWeight.w700, color: _habitDays.contains(d) ? Colors.white : p.muted)),
            ),
          ),
      ]),
      _label('Reminder time'),
      _field('Time', _habitTime == null ? 'No reminder' : _habitTime!.format(context), _pickHabitTime),
      if (_habitTime != null)
        Align(alignment: Alignment.centerRight, child: TextButton(onPressed: () => setState(() => _habitTime = null), child: const Text('Remove reminder'))),
      Text('DAYTIM reminds you on every scheduled day. Tick the habit each day to build your streak.', style: TextStyle(color: p.muted, fontSize: 12)),
    ];
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(context: context, initialDate: _date, firstDate: DateTime(2000), lastDate: DateTime(2100));
    if (d != null) setState(() => _date = d);
  }

  Future<void> _pickTime() async {
    final t = await showTimePicker(context: context, initialTime: _time);
    if (t != null) setState(() => _time = t);
  }

  Future<void> _pickDueTime() async {
    final t = await showTimePicker(context: context, initialTime: _dueTime ?? const TimeOfDay(hour: 9, minute: 0));
    if (t != null) setState(() => _dueTime = t);
  }

  Future<void> _pickImage() async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1600, imageQuality: 85);
    if (x != null) setState(() => _image = File(x.path));
  }

  Future<void> _save() async {
    final title = _title.text.trim();
    if (title.isEmpty) return;
    setState(() => _saving = true);
    final s = context.read<AppState>();
    final ed = widget.editing;
    final notes = _notes.text.trim();
    switch (_tab) {
      case 0:
        {
          final at = DateTime(_date.year, _date.month, _date.day, _time.hour, _time.minute);
          if (ed is EventItem) {
            await s.updateEvent(ed.id,
                title: title, startsAt: at, color: _color.value, notes: notes, image: _image, existingImageUrl: _existingImage, repeatRule: _repeat, remindMinutes: _remind, alertType: _alert);
          } else {
            await s.addEvent(title: title, startsAt: at, color: _color.value, notes: notes, image: _image, repeatRule: _repeat, remindMinutes: _remind, alertType: _alert);
          }
          break;
        }
      case 1:
        {
          if (_voiceMode == 'rec' && _voiceFile == null) {
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Record your voice first, or choose "DayTim speaks"')));
            setState(() => _saving = false);
            return;
          }
          final due = _hasDue ? _date : null;
          final dm = (_hasDue && _dueTime != null) ? _dueTime!.hour * 60 + _dueTime!.minute : null;
          if (ed is TaskItem) {
            await s.updateTask(ed.id, title, _priority, due, dm, _voiceMode, _voiceMode == 'rec' ? _voiceFile : null);
          } else {
            await s.addTask(title, _priority, due, dm, _voiceMode, _voiceMode == 'rec' ? _voiceFile : null);
          }
          break;
        }
      case 2:
        {
          if (ed is Habit) {
            await s.updateHabit(ed.id, title, description: notes, repeatDays: (_habitDays.toList()..sort()).join(','), remindTime: _habitTime == null ? null : _habitTime!.hour * 60 + _habitTime!.minute);
          } else {
            await s.addHabit(title, description: notes, repeatDays: (_habitDays.toList()..sort()).join(','), remindTime: _habitTime == null ? null : _habitTime!.hour * 60 + _habitTime!.minute);
          }
          break;
        }
      case 3:
        {
          if (ed is Countdown) {
            await s.updateCountdown(ed.id, title, _date, notes, _yearly);
          } else {
            await s.addCountdown(title, _date, notes, _yearly);
          }
          break;
        }
    }
    if (mounted) {
      showToast(context, _editing ? 'Changes saved' : '${_tabs[_tab]} added');
      Navigator.pop(context);
    }
  }

  Widget _chips<T>(List<MapEntry<String, T>> items, T value, void Function(T) onPick) {
    return Wrap(spacing: 8, runSpacing: 4, children: [
      for (final it in items)
        ChoiceChip(
          label: Text(it.key),
          selected: value == it.value,
          onSelected: (_) => setState(() => onPick(it.value)),
          selectedColor: DT.accent.withOpacity(.2),
          shape: const StadiumBorder(),
          showCheckmark: false,
        ),
    ]);
  }

  Widget _label(String t) => Padding(
        padding: const EdgeInsets.only(top: 14, bottom: 6),
        child: Text(t, style: TextStyle(color: Palette.of(context).muted, fontWeight: FontWeight.w600)),
      );

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final noun = _tabs[_tab].toLowerCase();
    return Padding(
      padding: EdgeInsets.fromLTRB(24, 24, 24, MediaQuery.of(context).viewInsets.bottom + 24),
      child: SingleChildScrollView(
        child: AnimatedSize(duration: const Duration(milliseconds: 250), curve: Curves.easeInOut, alignment: Alignment.topCenter, child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text(_editing ? 'Edit $noun' : 'Create something', style: serif(context, size: 26)),
            IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close)),
          ]),
          Text(_editing ? 'Changes save to your DayTim plan.' : 'It saves to your DayTim plan.', style: TextStyle(color: p.muted)),
          if (!_editing) ...[
            const SizedBox(height: 14),
            Wrap(spacing: 8, children: [
              for (var i = 0; i < _tabs.length; i++)
                ChoiceChip(
                  label: Text(_tabs[i]),
                  selected: _tab == i,
                  onSelected: (_) => setState(() => _tab = i),
                  selectedColor: DT.accent.withOpacity(.2),
                  shape: const StadiumBorder(),
                  showCheckmark: false,
                ),
            ]),
          ],
          const SizedBox(height: 16),
          TextField(controller: _title, decoration: InputDecoration(labelText: 'Title', hintText: _tab == 0 ? 'e.g. Team review' : null)),
          if (_tab == 0 || _tab == 3) ...[
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: _field('Date', Prefs.i.dateFmt.format(_date), _pickDate)),
              if (_tab == 0) ...[const SizedBox(width: 12), Expanded(child: _field('Time', _time.format(context), _pickTime))],
            ]),
          ],
          if (_tab == 0) ...[
            _label('Repeat'),
            _chips<String>([for (final r in repeatRules) MapEntry(r[0].toUpperCase() + r.substring(1), r)], _repeat, (v) => _repeat = v),
            _label('Reminder'),
            _chips<int?>([for (final e in _remindOptions.entries) MapEntry(e.key, e.value)], _remind, (v) => _remind = v),
            _label('Alert style'),
            _chips<String>([MapEntry('Message only', 'notify'), MapEntry('Message + Call', 'both'), MapEntry('Call only', 'call')], _alert, (v) => _alert = v),
            _label('Color'),
            Row(children: [
              for (final c in DT.eventColors)
                GestureDetector(
                  onTap: () => setState(() => _color = c),
                  child: Container(
                    margin: const EdgeInsets.only(right: 10),
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(color: c, shape: BoxShape.circle, border: Border.all(color: _color == c ? p.text : Colors.transparent, width: 3)),
                  ),
                ),
            ]),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _pickImage,
              icon: const Icon(Icons.image_outlined),
              label: Text(_image == null && _existingImage == null ? 'Add a photo' : 'Change photo'),
            ),
            if (_image != null || _existingImage != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: _image != null
                      ? Image.file(_image!, height: 120, width: double.infinity, fit: BoxFit.cover)
                      : Image.network(_existingImage!, height: 120, width: double.infinity, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox()),
                ),
              ),
          ],
          if (_tab == 1) ...[
            _label('Priority'),
            _chips<String>([for (final l in ['high', 'medium', 'low']) MapEntry(l, l)], _priority, (v) => _priority = v),
            SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Has a due date'), subtitle: const Text('Pick a time, or leave it for 9:00 AM'), value: _hasDue, activeColor: DT.accent, onChanged: (v) => setState(() => _hasDue = v)),
            if (_hasDue) Row(children: [
              Expanded(child: _field('Due date', Prefs.i.dateFmt.format(_date), _pickDate)),
              const SizedBox(width: 12),
              Expanded(child: _field('Time', _dueTime == null ? '9:00 AM (default)' : _dueTime!.format(context), _pickDueTime)),
            ]),
            if (_hasDue && _dueTime != null)
              Align(alignment: Alignment.centerRight, child: TextButton(onPressed: () => setState(() => _dueTime = null), child: const Text('Clear time'))),
            ..._voiceSection(),
          ],
          if (_tab == 3)
            SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Repeat every year'), value: _yearly, activeColor: DT.accent, onChanged: (v) => setState(() => _yearly = v)),
          if (_tab == 2) ..._habitSection(),
          if (_tab == 0 || _tab == 3) ...[
            const SizedBox(height: 12),
            TextField(controller: _notes, maxLines: 2, decoration: const InputDecoration(labelText: 'Notes')),
          ],
          const SizedBox(height: 18),
          Row(children: [
            Expanded(child: OutlinedButton(onPressed: () => Navigator.pop(context), style: OutlinedButton.styleFrom(shape: const StadiumBorder(), padding: const EdgeInsets.symmetric(vertical: 16)), child: const Text('Cancel'))),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton(
                onPressed: _saving ? null : _save,
                style: FilledButton.styleFrom(backgroundColor: DT.accent, foregroundColor: Colors.white, shape: const StadiumBorder(), padding: const EdgeInsets.symmetric(vertical: 16)),
                child: _saving
                    ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : Text(_editing ? 'Save changes' : 'Add ${_tabs[_tab]}', style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
            ),
          ]),
        ])),
      ),
    );
  }

  Widget _field(String label, String value, VoidCallback onTap) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: InputDecorator(decoration: InputDecoration(labelText: label), child: Text(value)),
      );
}