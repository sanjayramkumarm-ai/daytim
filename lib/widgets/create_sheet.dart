import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../state/app_state.dart';
import '../theme.dart';

/// initial: 0 Event, 1 Task, 2 Habit, 3 Countdown
Future<void> showCreateSheet(BuildContext context, {int initial = 0}) {
  final p = Palette.of(context);
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: p.card,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (_) => ChangeNotifierProvider.value(value: context.read<AppState>(), child: _CreateSheet(initial: initial)),
  );
}

class _CreateSheet extends StatefulWidget {
  final int initial;
  const _CreateSheet({required this.initial});
  @override
  State<_CreateSheet> createState() => _CreateSheetState();
}

class _CreateSheetState extends State<_CreateSheet> {
  late int _tab = widget.initial;
  final _title = TextEditingController();
  final _notes = TextEditingController();
  DateTime _date = DateTime.now();
  TimeOfDay _time = const TimeOfDay(hour: 9, minute: 0);
  Color _color = DT.accent;
  String _priority = 'medium';
  bool _yearly = false;
  File? _image;
  bool _saving = false;

  static const _tabs = ['Event', 'Task', 'Habit', 'Countdown'];

  Future<void> _pickDate() async {
    final d = await showDatePicker(context: context, initialDate: _date, firstDate: DateTime(2000), lastDate: DateTime(2100));
    if (d != null) setState(() => _date = d);
  }

  Future<void> _pickTime() async {
    final t = await showTimePicker(context: context, initialTime: _time);
    if (t != null) setState(() => _time = t);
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
    switch (_tab) {
      case 0:
        final at = DateTime(_date.year, _date.month, _date.day, _time.hour, _time.minute);
        await s.addEvent(title: title, startsAt: at, color: _color.toARGB32(), notes: _notes.text.trim(), image: _image);
        break;
      case 1:
        await s.addTask(title, _priority, _date);
        break;
      case 2:
        await s.addHabit(title);
        break;
      case 3:
        await s.addCountdown(title, _date, _notes.text.trim(), _yearly);
        break;
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(24, 24, 24, MediaQuery.of(context).viewInsets.bottom + 24),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text('Create something', style: serif(context, size: 26)),
            IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close)),
          ]),
          Text('It saves to your DayTim plan.', style: TextStyle(color: p.muted)),
          const SizedBox(height: 14),
          Wrap(spacing: 8, children: [
            for (var i = 0; i < _tabs.length; i++)
              ChoiceChip(label: Text(_tabs[i]), selected: _tab == i, onSelected: (_) => setState(() => _tab = i), selectedColor: DT.accent.withValues(alpha: .2), shape: const StadiumBorder(), showCheckmark: false),
          ]),
          const SizedBox(height: 16),
          TextField(controller: _title, decoration: InputDecoration(labelText: 'Title', hintText: _tab == 0 ? 'e.g. Team review' : null)),
          if (_tab != 2) ...[
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: _field('Date', DateFormat('dd/MM/yyyy').format(_date), _pickDate)),
              if (_tab == 0) ...[const SizedBox(width: 12), Expanded(child: _field('Time', _time.format(context), _pickTime))],
            ]),
          ],
          if (_tab == 0) ...[
            const SizedBox(height: 14),
            Row(children: [
              for (final c in DT.eventColors)
                GestureDetector(
                  onTap: () => setState(() => _color = c),
                  child: Container(
                    margin: const EdgeInsets.only(right: 10),
                    width: 38, height: 38,
                    decoration: BoxDecoration(color: c, shape: BoxShape.circle, border: Border.all(color: _color == c ? p.text : Colors.transparent, width: 3)),
                  ),
                ),
            ]),
            const SizedBox(height: 12),
            OutlinedButton.icon(onPressed: _pickImage, icon: const Icon(Icons.image_outlined), label: Text(_image == null ? 'Add a photo' : 'Change photo')),
            if (_image != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: ClipRRect(borderRadius: BorderRadius.circular(14), child: Image.file(_image!, height: 120, width: double.infinity, fit: BoxFit.cover)),
              ),
          ],
          if (_tab == 1) ...[
            const SizedBox(height: 12),
            Wrap(spacing: 8, children: [
              for (final l in ['high', 'medium', 'low'])
                ChoiceChip(label: Text(l), selected: _priority == l, onSelected: (_) => setState(() => _priority = l), selectedColor: DT.accent.withValues(alpha: .2), showCheckmark: false),
            ]),
          ],
          if (_tab == 3) SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Repeat every year'), value: _yearly, activeThumbColor: DT.accent, onChanged: (v) => setState(() => _yearly = v)),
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
                child: _saving ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : Text('Add ${_tabs[_tab]}', style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
            ),
          ]),
        ]),
      ),
    );
  }

  Widget _field(String label, String value, VoidCallback onTap) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: InputDecorator(decoration: InputDecoration(labelText: label), child: Text(value)),
      );
}
