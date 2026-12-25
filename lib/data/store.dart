import 'dart:async';

import 'package:flutter/widgets.dart';

import 'day.dart';
import 'device.dart';
import 'models.dart';
import 'reminders.dart';
import 'stats.dart';
import 'storage.dart';

/// App state. Every change notifies the UI and is written to the phone.
class Store extends ChangeNotifier {
  Store._(this._storage, this.device, this._now, this.data)
    : today = dayOf(_now()) {
    selected = today;
  }

  final Storage _storage;
  final Device device;
  final DateTime Function() _now;
  AppData data;

  DateTime today;

  /// The day shown on the Today tab.
  late DateTime selected;

  /// The last write failed, for example because the phone is full.
  bool saveFailed = false;

  /// The page a tapped notification or widget asks for. The home screen goes
  /// there and sets it back to null.
  final opening = ValueNotifier<Opening?>(null);

  Timer? _timer;
  Future<void> _writing = Future.value();
  Future<void> _publishing = Future.value();

  static Future<Store> open(
    Storage storage, {
    Device device = const Device(),
    DateTime Function() now = DateTime.now,
  }) async {
    AppData? data;
    try {
      data = await storage.read(AppData.fromJson);
    } on Object catch (e) {
      debugPrint('Hobbyist: could not load saved data: $e');
    }
    return Store._(storage, device, now, data ?? AppData.fresh(dayOf(now())));
  }

  void _changed() {
    notifyListeners();
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 400), flush);
  }

  /// Writes now. Called when the app leaves the screen, so nothing waits on
  /// the timer.
  Future<void> flush() {
    if (_timer == null) return _writing;
    _timer!.cancel();
    _timer = null;
    final json = data.toJson();
    return _writing = _writing.then((_) async {
      var failed = false;
      try {
        await _storage.write(json);
      } on Object catch (e) {
        debugPrint('Hobbyist: could not save: $e');
        failed = true;
      }
      if (failed != saveFailed) {
        saveFailed = failed;
        notifyListeners();
      }
      await _publish();
    });
  }

  /// One at a time, so an older state never lands on top of a newer one.
  Future<void> _publish() => _publishing = _publishing.then((_) async {
    try {
      await device.publish(data, today);
    } on Object catch (e) {
      debugPrint('Hobbyist: could not update widgets and reminders: $e');
    }
  });

  /// Takes in what was ticked on a widget or a notification, then brings both
  /// up to date. Called when the app starts or comes back.
  Future<void> sync() async {
    refreshToday();
    try {
      final ticks = await device.readTicks();
      if (ticks != null) {
        if (data.applyTicks(decodeTicks(ticks), today)) _changed();
        await flush();
        // Until they are saved here, they have to stay there.
        if (!saveFailed) await device.clearTicks(ticks);
      }
    } on Object catch (e) {
      debugPrint('Hobbyist: could not read ticks: $e');
    }
    await _publish();
  }

  /// Moves on to the new day if the app was left open overnight.
  void refreshToday() {
    final now = dayOf(_now());
    if (now == today) return;
    if (selected == today) selected = now;
    today = now;
    notifyListeners();
  }

  void select(DateTime day) {
    if (day.isAfter(today) || day == selected) return;
    selected = day;
    notifyListeners();
  }

  /// Sets a habit to done, missed, or back to blank with null.
  void mark(DateTime day, String habitId, bool? value) {
    data.setMark(day, habitId, value);
    _changed();
  }

  void setNote(DateTime day, String note) {
    final log = data.logOn(day);
    if (log.note == note.trim()) return;
    data.putLog(day, DayLog(marks: log.marks, note: note.trim()));
    _changed();
  }

  void setReview(DateTime sunday, WeekReview review) {
    review.isEmpty
        ? data.reviews.remove(sunday.key)
        : data.reviews[sunday.key] = review;
    _changed();
  }

  void setAnswer(DateTime sunday, ReviewField field, String text) {
    final review = data.reviewFor(sunday);
    final answers = {...review.answers};
    final t = text.trim();
    t.isEmpty ? answers.remove(field) : answers[field] = t;
    setReview(sunday, review.copyWith(answers: answers));
  }

  void setSaved(DateTime sunday, String digits) => setReview(
    sunday,
    data.reviewFor(sunday).copyWith(saved: int.tryParse(digits) ?? 0),
  );

  void setCommitment(int rule, String text) {
    final t = text.trim();
    t.isEmpty ? data.commitments.remove(rule) : data.commitments[rule] = t;
    _changed();
  }

  List<Habit> get habits => data.habitsOn(today);

  void addHabit(String name, String icon) {
    data.habits = [
      ...data.habits,
      Habit(
        id: 'h${_now().microsecondsSinceEpoch}-${data.habits.length}',
        name: name.trim(),
        icon: icon,
        // Habits picked at setup count for every day; later ones start today,
        // so adding one never lowers a past score.
        from: data.onboarded ? today : null,
      ),
    ];
    _changed();
  }

  void editHabit(String id, String name, String icon) {
    data.habits = [
      for (final h in data.habits)
        h.id == id ? h.copyWith(name: name.trim(), icon: icon) : h,
    ];
    _changed();
  }

  /// Past days keep their marks and scores.
  void removeHabit(String id) {
    final marked = data.logs.values.any((l) => l.marks.containsKey(id));
    data.habits = [
      for (final h in data.habits)
        if (h.id != id) h else if (marked) h.copyWith(until: today),
    ];
    data.reminders = [
      for (final r in data.reminders)
        if (r.habitId != id) r,
    ];
    _changed();
  }

  /// The first number no reminder uses.
  int get freeReminderId {
    final used = {for (final r in data.reminders) r.id};
    return Iterable<int>.generate(16).firstWhere((n) => !used.contains(n));
  }

  /// Adds [reminder], or replaces the one with its id.
  void putReminder(Reminder reminder) {
    final known = data.reminders.any((r) => r.id == reminder.id);
    data.reminders = [
      for (final r in data.reminders) r.id == reminder.id ? reminder : r,
      if (!known) reminder,
    ];
    _changed();
  }

  void removeReminder(int id) {
    data.reminders = [
      for (final r in data.reminders)
        if (r.id != id) r,
    ];
    _changed();
  }

  void setCurrency(String c) {
    data.currency = c;
    _changed();
  }

  void setLook(Look look) {
    data.look = look;
    _changed();
  }

  void finishOnboarding() {
    data.onboarded = true;
    data.startedOn = today;
    _changed();
  }

  Future<void> eraseEverything() {
    _timer?.cancel();
    _timer = null;
    data = AppData.fresh(today);
    selected = today;
    notifyListeners();
    return _writing = _writing.then((_) async {
      await _storage.clear();
      final ticks = await device.readTicks();
      if (ticks != null) await device.clearTicks(ticks);
      await _publish();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    opening.dispose();
    super.dispose();
  }
}

/// Today, or the review of the week that ends on [review].
class Opening {
  const Opening({this.review});
  final DateTime? review;
}

/// Makes the [Store] available to a subtree and rebuilds it on changes.
class StoreScope extends InheritedNotifier<Store> {
  const StoreScope({super.key, required Store store, required super.child})
    : super(notifier: store);

  static Store of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<StoreScope>()!.notifier!;

  /// For event handlers: reads without subscribing.
  static Store read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<StoreScope>()!.notifier!;
}
