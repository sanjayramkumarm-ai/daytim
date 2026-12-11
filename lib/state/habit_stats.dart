import '../models/models.dart';
import 'app_state.dart';

class HabitStat {
  final int streak, best, total, done30, scheduled30;
  const HabitStat({required this.streak, required this.best, required this.total, required this.done30, required this.scheduled30});
  int get rate => scheduled30 == 0 ? 0 : (done30 * 100 / scheduled30).round();
}

/// Streaks, totals and the 30-day success rate for one habit.
/// The success rate starts counting from your first check-in, so a new habit is not "missed" for days before it existed.
HabitStat habitStat(AppState s, Habit h) {
  final today = dateOnly(DateTime.now());
  DateTime? first;
  var total = 0, best = 0, run = 0;
  for (var i = 365; i >= 0; i--) {
    final d = today.subtract(Duration(days: i));
    final done = s.habitDone(h.id, d);
    if (done) {
      total++;
      first ??= d;
    }
    if (!h.scheduledOn(d)) continue;
    if (done) {
      run++;
      if (run > best) best = run;
    } else if (!sameDay(d, today)) {
      run = 0;
    }
  }
  var done30 = 0, scheduled30 = 0;
  final f = first;
  if (f != null) {
    final limit = today.subtract(const Duration(days: 29));
    var d = f.isAfter(limit) ? f : limit;
    while (!d.isAfter(today)) {
      if (h.scheduledOn(d) && !(sameDay(d, today) && !s.habitDone(h.id, d))) {
        scheduled30++;
        if (s.habitDone(h.id, d)) done30++;
      }
      d = DateTime(d.year, d.month, d.day + 1);
    }
  }
  return HabitStat(streak: s.streak(h.id), best: best, total: total, done30: done30, scheduled30: scheduled30);
}