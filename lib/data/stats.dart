import 'day.dart';
import 'models.dart';

/// How one day went. Mirrors the Score and Done % columns of the Daily Log.
class DayScore {
  const DayScore(this.done, this.total, this.logged);
  final int done;
  final int total;

  /// At least one habit was marked, yes or no. Unlogged days don't count
  /// towards averages.
  final bool logged;

  double get ratio => total == 0 ? 0 : done / total;
  bool get perfect => logged && total > 0 && done == total;
}

class HabitStat {
  const HabitStat(this.habit, this.done, this.rate);
  final Habit habit;
  final int done;
  final double rate;
}

class MonthStat {
  const MonthStat(this.month, this.average, this.logged);
  final int month;
  final double average;
  final int logged;
}

/// The Dashboard sheet for one year.
class YearStats {
  const YearStats({
    required this.year,
    required this.logged,
    required this.average,
    required this.perfect,
    required this.bestStreak,
    required this.reviewsDone,
    required this.reviewsTotal,
    required this.saved,
    required this.habits,
    required this.months,
  });

  final int year;
  final int logged;
  final double average;
  final int perfect;
  final int bestStreak;
  final int reviewsDone;
  final int reviewsTotal;
  final int saved;
  final List<HabitStat> habits;
  final List<MonthStat> months;
}

extension Stats on AppData {
  List<Habit> habitsOn(DateTime day) => [
    for (final h in habits)
      if (h.activeOn(day)) h,
  ];

  DayLog logOn(DateTime day) => logs[day.key] ?? const DayLog();

  /// Marked either way, done or missed.
  bool markedOn(Habit habit, DateTime day) =>
      logOn(day).marks.containsKey(habit.id);

  /// Sets a habit to done, missed, or back to blank with null.
  void setMark(DateTime day, String habitId, bool? value) {
    final log = logOn(day);
    final marks = {...log.marks};
    value == null ? marks.remove(habitId) : marks[habitId] = value;
    putLog(day, DayLog(marks: marks, note: log.note));
  }

  void putLog(DateTime day, DayLog log) =>
      log.isEmpty ? logs.remove(day.key) : logs[day.key] = log;

  DayScore scoreOn(DateTime day) {
    final active = habitsOn(day);
    final marks = logOn(day).marks;
    return DayScore(
      active.where((h) => marks[h.id] == true).length,
      active.length,
      active.any((h) => marks.containsKey(h.id)),
    );
  }

  /// Perfect days in a row up to [today]. Today only breaks the streak once
  /// it is over.
  int currentStreak(DateTime today) {
    var day = scoreOn(today).perfect ? today : today.plusDays(-1);
    var n = 0;
    while (scoreOn(day).perfect) {
      n++;
      day = day.plusDays(-1);
    }
    return n;
  }

  /// "Never miss twice": the day before [day] was logged, without [habit].
  bool missedBefore(Habit habit, DateTime day) {
    final before = day.plusDays(-1);
    return habit.activeOn(before) &&
        scoreOn(before).logged &&
        logOn(before).marks[habit.id] != true;
  }

  WeekReview reviewFor(DateTime sunday) =>
      reviews[sunday.key] ?? const WeekReview();

  int get firstYear {
    var first = startedOn.year;
    for (final key in logs.keys.followedBy(reviews.keys)) {
      final y = parseDay(key)!.year;
      if (y < first) first = y;
    }
    return first;
  }

  /// Weeks to show for [year], newest first: from the first week with anything
  /// in it up to the current one.
  List<DateTime> reviewWeeks(int year, DateTime today) {
    var first = startedOn.sunday;
    for (final key in reviews.keys) {
      final d = parseDay(key)!;
      if (d.isBefore(first)) first = d;
    }
    return [
      for (var d = today.sunday; !d.isBefore(first); d = d.plusDays(-7))
        if (d.year == year) d,
    ];
  }

  YearStats yearStats(int year, DateTime today) {
    final days = <DateTime, DayScore>{};
    final keys = logs.keys.toList()..sort();
    for (final key in keys) {
      final day = parseDay(key)!;
      if (day.year != year) continue;
      final s = scoreOn(day);
      if (s.logged) days[day] = s;
    }

    double mean(Iterable<DayScore> s) =>
        s.isEmpty ? 0 : s.fold(0.0, (a, b) => a + b.ratio) / s.length;

    var best = 0, run = 0;
    DateTime? last;
    for (final e in days.entries) {
      if (!e.value.perfect) {
        run = 0;
      } else {
        run = last != null && last.plusDays(1) == e.key ? run + 1 : 1;
        if (run > best) best = run;
      }
      last = e.key;
    }

    final yearReviews = [
      for (final e in reviews.entries)
        if (parseDay(e.key)!.year == year) e.value,
    ];

    return YearStats(
      year: year,
      logged: days.length,
      average: mean(days.values),
      perfect: days.values.where((s) => s.perfect).length,
      bestStreak: best,
      reviewsDone: yearReviews.where((r) => r.done).length,
      reviewsTotal: sundaysInYear(year),
      saved: yearReviews.fold(0, (a, r) => a + r.saved),
      habits: [
        for (final h in habitsOn(today))
          () {
            final counted = days.keys.where(h.activeOn).toList();
            final done = counted
                .where((d) => logOn(d).marks[h.id] == true)
                .length;
            return HabitStat(
              h,
              done,
              counted.isEmpty ? 0 : done / counted.length,
            );
          }(),
      ],
      months: [
        for (var m = 1; m <= 12; m++)
          () {
            final s = [
              for (final e in days.entries)
                if (e.key.month == m) e.value,
            ];
            return MonthStat(m, mean(s), s.length);
          }(),
      ],
    );
  }
}

String percent(double v) => '${(v * 100).round()}%';

/// `₹12,500`
String money(String currency, int amount) {
  final digits = amount.toString();
  final out = StringBuffer(currency);
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) out.write(',');
    out.write(digits[i]);
  }
  return out.toString();
}

String plural(int n, String one, [String? many]) =>
    '$n ${n == 1 ? one : many ?? '${one}s'}';

/// The line under today's score.
String scoreLine(DayScore s, {required bool isToday}) {
  if (s.total == 0) return 'No habits on this day';
  if (s.perfect) return 'Perfect day';
  if (!s.logged) return isToday ? 'Nothing logged yet' : 'Not logged';
  final left = s.total - s.done;
  return isToday ? '$left to go' : '${s.done} of ${s.total} done';
}

/// The line under that. A past day only speaks of a streak it was part of.
String? streakLine(AppData data, DateTime day, DateTime today) {
  final isToday = day == today;
  if (!isToday && !data.scoreOn(day).perfect) return null;
  return switch (data.currentStreak(day)) {
    0 => 'Finish every habit to start a streak.',
    1 => isToday ? '1 perfect day. Make it two.' : null,
    final n => '$n perfect days in a row.',
  };
}
