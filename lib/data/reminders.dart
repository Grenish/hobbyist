import 'day.dart';
import 'models.dart';
import 'stats.dart';

/// What a reminder is about, which also decides when it can be skipped.
enum ReminderKind { day, habit, review }

/// A nudge at the same time on chosen days of the week.
class Reminder {
  const Reminder({
    required this.id,
    required this.kind,
    this.habitId,
    required this.hour,
    this.minute = 0,
    this.days = everyDay,
    this.message = '',
    this.on = true,
  });

  static const everyDay = {1, 2, 3, 4, 5, 6, 7};

  /// Small and never reused while the reminder exists: it is part of the
  /// number the phone knows each notification by.
  final int id;
  final ReminderKind kind;
  final String? habitId;
  final int hour;
  final int minute;

  /// 1 is Monday. A review reminder always keeps to Sunday.
  final Set<int> days;

  /// The user's own words, or empty for the usual ones.
  final String message;
  final bool on;

  Reminder copyWith({
    int? hour,
    int? minute,
    Set<int>? days,
    String? message,
    bool? on,
  }) => Reminder(
    id: id,
    kind: kind,
    habitId: habitId,
    hour: hour ?? this.hour,
    minute: minute ?? this.minute,
    days: days ?? this.days,
    message: message ?? this.message,
    on: on ?? this.on,
  );

  /// The same time and days, for something else.
  Reminder about(ReminderKind kind, [String? habitId]) => Reminder(
    id: id,
    kind: kind,
    habitId: habitId,
    hour: hour,
    minute: minute,
    days: days,
    message: message,
    on: on,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'kind': kind.name,
    'habit': ?habitId,
    'hour': hour,
    'minute': minute,
    'days': days.toList()..sort(),
    if (message.isNotEmpty) 'message': message,
    'on': on,
  };

  static Reminder fromJson(Map<String, dynamic> j) => Reminder(
    id: j['id'] as int,
    kind: ReminderKind.values.byName(j['kind'] as String),
    habitId: j['habit'] as String?,
    hour: j['hour'] as int,
    minute: j['minute'] as int? ?? 0,
    days: {for (final d in j['days'] as List) d as int},
    message: j['message'] as String? ?? '',
    on: j['on'] as bool? ?? true,
  );
}

const maxReminders = 12;

/// iOS keeps the 64 soonest notifications of an app and drops the rest.
const maxNudges = 60;

/// One notification on its way: a reminder on one day.
class Nudge {
  const Nudge({
    required this.reminder,
    required this.day,
    required this.title,
    this.body,
  });

  final Reminder reminder;
  final DateTime day;
  final String title;
  final String? body;

  /// The same for a reminder and day every time, and different for any two
  /// within ten years.
  int get id => day.difference(DateTime.utc(2020)).inDays * 16 + reminder.id;

  /// The clock time to show it at, in whatever time zone the phone is in.
  DateTime get at =>
      DateTime(day.year, day.month, day.day, reminder.hour, reminder.minute);
}

/// What to schedule at [now], soonest first. Anything already done today is
/// left out, so the phone never asks twice.
List<Nudge> nudges(AppData data, DateTime now, {int limit = maxNudges}) {
  if (!data.onboarded) return const [];
  final today = dayOf(now);
  final active = data.reminders.where((r) => r.on).toList()
    ..sort(
      (a, b) => (a.hour * 60 + a.minute).compareTo(b.hour * 60 + b.minute),
    );
  final out = <Nudge>[];
  for (var i = 0; i < limit && out.length < limit; i++) {
    final day = today.plusDays(i);
    for (final r in active) {
      final due = switch (r.kind) {
        ReminderKind.review =>
          day.weekday == DateTime.sunday && !data.reviewFor(day).done,
        ReminderKind.day =>
          r.days.contains(day.weekday) &&
              data.habitsOn(day).any((h) => !data.markedOn(h, day)),
        ReminderKind.habit =>
          r.days.contains(day.weekday) &&
              data
                  .habitsOn(day)
                  .any((h) => h.id == r.habitId && !data.markedOn(h, day)),
      };
      if (!due) continue;
      final (title, body) = wordsFor(r, data);
      final nudge = Nudge(reminder: r, day: day, title: title, body: body);
      if (nudge.at.isAfter(now)) out.add(nudge);
    }
  }
  return out.length > limit ? out.sublist(0, limit) : out;
}

/// Title and text. They are written weeks ahead, so they never mention a
/// score or a streak.
(String, String?) wordsFor(Reminder r, AppData data) {
  final own = r.message.isEmpty ? null : r.message;
  switch (r.kind) {
    case ReminderKind.habit:
      final name = reminderHabit(r, data)?.name ?? 'your habit';
      return own == null
          ? ('Time for $name', 'Tick it off when you are done.')
          : (own, name);
    case ReminderKind.review:
      return (
        own ?? 'Your weekly review',
        own == null ? 'Ten minutes to look back on the week.' : 'Weekly review',
      );
    case ReminderKind.day:
      if (own != null) return (own, 'Open today’s list');
      return switch (r.hour) {
        < 12 => ('Today’s list is ready', 'Pick one habit and start there.'),
        < 17 => ('How is today going?', 'There is still time for every habit.'),
        _ => ('How did today go?', 'Tick off what you did.'),
      };
  }
}

Habit? reminderHabit(Reminder r, AppData data) =>
    data.habits.where((h) => h.id == r.habitId).firstOrNull;

/// What the reminder is for, in a list: `Exercise`, `The whole day`.
String reminderName(Reminder r, AppData data) => switch (r.kind) {
  ReminderKind.day => 'The whole day',
  ReminderKind.review => 'Weekly review',
  ReminderKind.habit => reminderHabit(r, data)?.name ?? 'Habit',
};

/// `Every day`, `Weekdays`, `Mon, Wed, Fri`
String reminderDays(Reminder r) {
  if (r.kind == ReminderKind.review) return 'Sundays';
  final days = r.days.toList()..sort();
  return switch (days) {
    _ when days.length == 7 => 'Every day',
    [1, 2, 3, 4, 5] => 'Weekdays',
    [6, 7] => 'Weekends',
    [final d] => '${weekdays[d - 1]}s',
    _ => days.map((d) => weekdays[d - 1].substring(0, 3)).join(', '),
  };
}
