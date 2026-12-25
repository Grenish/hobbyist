import 'day.dart';
import 'reminders.dart';

/// One habit. [from] is null for habits chosen at setup (they count for every
/// day); [until] is the first day it no longer counts.
class Habit {
  const Habit({
    required this.id,
    required this.name,
    required this.icon,
    this.from,
    this.until,
  });

  final String id;
  final String name;
  final String icon;
  final DateTime? from;
  final DateTime? until;

  bool activeOn(DateTime day) =>
      (from == null || !day.isBefore(from!)) &&
      (until == null || day.isBefore(until!));

  Habit copyWith({String? name, String? icon, DateTime? until}) => Habit(
    id: id,
    name: name ?? this.name,
    icon: icon ?? this.icon,
    from: from,
    until: until ?? this.until,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'icon': icon,
    if (from != null) 'from': from!.key,
    if (until != null) 'until': until!.key,
  };

  static Habit fromJson(Map<String, dynamic> j) => Habit(
    id: j['id'] as String,
    name: j['name'] as String,
    icon: j['icon'] as String? ?? 'star',
    from: j['from'] == null ? null : parseDay(j['from'] as String),
    until: j['until'] == null ? null : parseDay(j['until'] as String),
  );
}

/// A row of the Daily Log. A habit is done (true), missed (false) or absent
/// from [marks] when it was left blank.
class DayLog {
  const DayLog({this.marks = const {}, this.note = ''});

  final Map<String, bool> marks;
  final String note;

  bool get isEmpty => marks.isEmpty && note.isEmpty;

  Map<String, Object?> toJson() => {
    'marks': marks,
    if (note.isNotEmpty) 'note': note,
  };

  static DayLog fromJson(Map<String, dynamic> j) => DayLog(
    marks: Map<String, bool>.from(j['marks'] as Map? ?? const {}),
    note: j['note'] as String? ?? '',
  );
}

/// The questions of the Weekly Review sheet, in its order.
enum ReviewField {
  win('Biggest win', 'What went well this week?'),
  wrong('What went wrong?', 'Be honest. Nobody else reads this.'),
  improve('One improvement for next week', 'Pick just one thing.'),
  career('Career and skill progress', 'What did you learn or ship?'),
  health('Health progress', 'Training, sleep, food, energy.');

  const ReviewField(this.label, this.hint);
  final String label;
  final String hint;
}

class WeekReview {
  const WeekReview({
    this.done = false,
    this.answers = const {},
    this.saved = 0,
  });

  final bool done;
  final Map<ReviewField, String> answers;
  final int saved;

  bool get isEmpty => !done && answers.isEmpty && saved == 0;

  WeekReview copyWith({
    bool? done,
    Map<ReviewField, String>? answers,
    int? saved,
  }) => WeekReview(
    done: done ?? this.done,
    answers: answers ?? this.answers,
    saved: saved ?? this.saved,
  );

  Map<String, Object?> toJson() => {
    'done': done,
    'saved': saved,
    for (final e in answers.entries) e.key.name: e.value,
  };

  static WeekReview fromJson(Map<String, dynamic> j) => WeekReview(
    done: j['done'] as bool? ?? false,
    saved: (j['saved'] as num?)?.toInt() ?? 0,
    answers: {
      for (final f in ReviewField.values)
        if ((j[f.name] as String? ?? '').isNotEmpty) f: j[f.name] as String,
    },
  );
}

enum Look {
  system('System'),
  light('Light'),
  dark('Dark');

  const Look(this.label);
  final String label;
}

const currencies = ['₹', r'$', '€', '£', '¥'];

/// Everything the app remembers.
class AppData {
  AppData({
    this.onboarded = false,
    required this.startedOn,
    required this.habits,
    Map<String, DayLog>? logs,
    Map<String, WeekReview>? reviews,
    Map<int, String>? commitments,
    List<Reminder>? reminders,
    this.currency = '₹',
    this.look = Look.system,
  }) : logs = logs ?? {},
       reviews = reviews ?? {},
       commitments = commitments ?? {},
       reminders = reminders ?? [];

  bool onboarded;
  DateTime startedOn;
  List<Habit> habits;

  /// Keyed by day.
  final Map<String, DayLog> logs;

  /// Keyed by the Sunday that closes the week.
  final Map<String, WeekReview> reviews;

  /// Keyed by rule number.
  final Map<int, String> commitments;
  List<Reminder> reminders;
  String currency;
  Look look;

  static AppData fresh(DateTime today) =>
      AppData(startedOn: today, habits: List.of(starterHabits));

  Map<String, Object?> toJson() => {
    'version': 1,
    'onboarded': onboarded,
    'startedOn': startedOn.key,
    'habits': [for (final h in habits) h.toJson()],
    'logs': {for (final e in logs.entries) e.key: e.value.toJson()},
    'reviews': {for (final e in reviews.entries) e.key: e.value.toJson()},
    'commitments': {for (final e in commitments.entries) '${e.key}': e.value},
    'reminders': [for (final r in reminders) r.toJson()],
    'currency': currency,
    'look': look.name,
  };

  static AppData fromJson(Map<String, dynamic> j) => AppData(
    onboarded: j['onboarded'] as bool? ?? false,
    startedOn: parseDay(j['startedOn'] as String)!,
    habits: [
      for (final h in j['habits'] as List)
        Habit.fromJson(h as Map<String, dynamic>),
    ],
    logs: {
      for (final e in (j['logs'] as Map<String, dynamic>).entries)
        if (parseDay(e.key) != null)
          e.key: DayLog.fromJson(e.value as Map<String, dynamic>),
    },
    reviews: {
      for (final e in (j['reviews'] as Map<String, dynamic>).entries)
        if (parseDay(e.key) != null)
          e.key: WeekReview.fromJson(e.value as Map<String, dynamic>),
    },
    commitments: {
      for (final e in (j['commitments'] as Map<String, dynamic>).entries)
        int.parse(e.key): e.value as String,
    },
    // Saves from before 0.2 have none.
    reminders: [
      for (final r in j['reminders'] as List? ?? const [])
        Reminder.fromJson(r as Map<String, dynamic>),
    ],
    currency: j['currency'] as String? ?? '₹',
    look: Look.values.asNameMap()[j['look']] ?? Look.system,
  );
}

const starterHabits = [
  Habit(id: 'exercise', name: 'Exercise', icon: 'exercise'),
  Habit(id: 'skill', name: 'Skill (1 hr)', icon: 'skill'),
  Habit(id: 'reading', name: 'Reading (30 min)', icon: 'book'),
  Habit(id: 'money', name: 'Money tracked', icon: 'money'),
  Habit(id: 'business', name: 'Business (30 min)', icon: 'business'),
];

/// More than this stops fitting on one screen, and stops being a daily list.
const maxHabits = 8;

/// Icon choices for a habit. Each platform maps these to its own icon set.
const habitIcons = [
  'exercise', 'walk', 'heart', 'sleep', //
  'water', 'food', 'book', 'skill',
  'write', 'code', 'music', 'art',
  'money', 'business', 'people', 'star',
];

class Rule {
  const Rule(this.number, this.title, this.action, this.target);
  final int number;
  final String title;
  final String action;
  final String target;
}

/// The Rules & Goals sheet.
const rules = [
  Rule(
    1,
    'Consistency over motivation',
    'Never miss twice',
    'Show up even on low-energy days',
  ),
  Rule(
    2,
    'Build a strong body',
    'Strength train 3–4x a week and walk 8k–10k steps',
    'Weekly workouts',
  ),
  Rule(
    3,
    'Develop a valuable skill',
    'Sales, negotiation, communication, AI or tech',
    '1 focused hour daily',
  ),
  Rule(
    4,
    'Control your money',
    'Save first, track spending, build an emergency fund',
    'Monthly savings rate',
  ),
  Rule(
    5,
    'Protect attention',
    'No social media in the first hour, and less scrolling',
    'Focused hours per day',
  ),
  Rule(
    6,
    'Choose your circle',
    'Spend time with honest, growth-minded people',
    'Meaningful connections per week',
  ),
  Rule(
    7,
    'Do uncomfortable things',
    'Make hard calls, ask, handle rejection',
    '1 brave action daily',
  ),
  Rule(
    8,
    'Build something of your own',
    'Validate a customer problem and test an offer',
    'Customers talked to per week',
  ),
  Rule(
    9,
    'Master emotions',
    'Pause before reacting and stop chasing validation',
    'Daily reflection',
  ),
  Rule(
    10,
    'Review every Sunday',
    'Check health, career, money, learning and relationships',
    '52 weekly reviews',
  ),
];
