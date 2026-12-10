import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../state/app_state.dart';
import '../state/prefs.dart';
import '../theme.dart';

const double _kField = 56;
const double _kRadius = 14;
const double _kGap = 14;

const _categories = <String, int>{
  'Study': 0xFF3B82F6,
  'Work': 0xFF8B5CF6,
  'Gym': 0xFFEF4444,
  'Family': 0xFF22C55E,
  'Personal': 0xFFF59E0B,
  'Health': 0xFFE8501F,
};
const _repeats = <String, String>{'Never': 'none', 'Daily': 'daily', 'Weekly': 'weekly', 'Monthly': 'monthly', 'Yearly': 'yearly'};

/// Opens the "Add event" popup for [day] (the date the user tapped on the calendar).
Future<void> showDayEventDialog(BuildContext context, DateTime day) {
  final state = context.read<AppState>();
  return showDialog(context: context, builder: (_) => _DayEventDialog(state: state, day: day));
}

class _DayEventDialog extends StatefulWidget {
  final AppState state;
  final DateTime day;
  const _DayEventDialog({required this.state, required this.day});
  @override
  State<_DayEventDialog> createState() => _DayEventDialogState();
}

class _DayEventDialogState extends State<_DayEventDialog> {
  final _title = TextEditingController();
  late DateTime _date = DateTime(widget.day.year, widget.day.month, widget.day.day);
  TimeOfDay _time = const TimeOfDay(hour: 9, minute: 0);
  String _category = 'Health';
  String _repeat = 'none';
  int? _remind = 60;
  bool _saving = false;

  InputDecoration _dec(BuildContext c, {String? hint}) {
    final b = Palette.of(c).border;
    OutlineInputBorder border(Color col, [double w = 1]) =>
        OutlineInputBorder(borderRadius: BorderRadius.circular(_kRadius), borderSide: BorderSide(color: col, width: w));
    return InputDecoration(
      hintText: hint,
      isDense: false,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      enabledBorder: border(b),
      border: border(b),
      focusedBorder: border(DT.accent, 1.5),
    );
  }

  Widget _tapField(BuildContext c, String text, IconData icon, VoidCallback onTap) => SizedBox(
        height: _kField,
        child: InkWell(
          borderRadius: BorderRadius.circular(_kRadius),
          onTap: onTap,
          child: InputDecorator(
            decoration: _dec(c).copyWith(suffixIcon: Icon(icon, size: 20)),
            child: Text(text, style: const TextStyle(fontSize: 16)),
          ),
        ),
      );

  Widget _drop<T>(BuildContext c, T value, Map<String, T> items, void Function(T) onPick) => SizedBox(
        height: _kField,
        child: DropdownButtonFormField<T>(
          value: value,
          isExpanded: true,
          decoration: _dec(c),
          borderRadius: BorderRadius.circular(_kRadius),
          items: [for (final e in items.entries) DropdownMenuItem<T>(value: e.value, child: Text(e.key, style: const TextStyle(fontSize: 16)))],
          onChanged: (v) {
            if (v is T) setState(() => onPick(v));
          },
        ),
      );

  Future<void> _save() async {
    final title = _title.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please enter an event title')));
      return;
    }
    setState(() => _saving = true);
    await widget.state.addEvent(
      title: title,
      startsAt: DateTime(_date.year, _date.month, _date.day, _time.hour, _time.minute),
      color: _categories[_category]!,
      repeatRule: _repeat,
      remindMinutes: _remind,
    );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Dialog(
      backgroundColor: p.card,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text('Add event', style: serif(context, size: 22)),
              IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close), visualDensity: VisualDensity.compact),
            ]),
            const SizedBox(height: _kGap),
            SizedBox(height: _kField, child: TextField(controller: _title, textCapitalization: TextCapitalization.sentences, style: const TextStyle(fontSize: 16), decoration: _dec(context, hint: 'Event title'))),
            const SizedBox(height: _kGap),
            _tapField(context, Prefs.i.dateFmt.format(_date), Icons.calendar_today_outlined, () async {
              final d = await showDatePicker(context: context, initialDate: _date, firstDate: DateTime(2000), lastDate: DateTime(2100));
              if (d != null) setState(() => _date = d);
            }),
            const SizedBox(height: _kGap),
            _tapField(context, _time.format(context), Icons.access_time, () async {
              final t = await showTimePicker(context: context, initialTime: _time);
              if (t != null) setState(() => _time = t);
            }),
            const SizedBox(height: _kGap),
            _drop<String>(context, _category, {for (final k in _categories.keys) k: k}, (v) => _category = v),
            const SizedBox(height: _kGap),
            _drop<String>(context, _repeat, _repeats, (v) => _repeat = v),
            const SizedBox(height: _kGap),
            _drop<int?>(context, _remind, const {'No reminder': null, 'At time': 0, '10 min before': 10, '30 min before': 30, '1 hour before': 60, '1 day before': 1440}, (v) => _remind = v),
            const SizedBox(height: 20),
            SizedBox(
              height: _kField,
              child: FilledButton(
                onPressed: _saving ? null : _save,
                style: FilledButton.styleFrom(backgroundColor: DT.accent, foregroundColor: Colors.white, shape: const StadiumBorder()),
                child: _saving
                    ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Text('Save event', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}