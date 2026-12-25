import 'dart:async';

import 'package:flutter/widgets.dart';

import 'day.dart';
import 'models.dart';
import 'stats.dart';
import 'storage.dart';

/// App state. Every change notifies the UI and is written to the phone.
class Store extends ChangeNotifier {
  Store._(this._storage, this._now, this.data) : today = dayOf(_now()) {
    selected = today;
  }

  final Storage _storage;
  final DateTime Function() _now;
  AppData data;

  DateTime today;

  /// The day shown on the Today tab.
  late DateTime selected;

  /// The last write failed, for example because the phone is full.
  bool saveFailed = false;

  Timer? _timer;
  Future<void> _writing = Future.value();

  static Future<Store> open(
    Storage storage, {
    DateTime Function() now = DateTime.now,
  }) async {
    AppData? data;
    try {
      data = await storage.read(AppData.fromJson);
    } on Object catch (e) {
      debugPrint('Hobbyist: could not load saved data: $e');
    }
    return Store._(storage, now, data ?? AppData.fresh(dayOf(now())));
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
    });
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
    final log = data.logOn(day);
    final marks = {...log.marks};
    value == null ? marks.remove(habitId) : marks[habitId] = value;
    _putLog(day, DayLog(marks: marks, note: log.note));
  }

  void setNote(DateTime day, String note) {
    final log = data.logOn(day);
    if (log.note == note.trim()) return;
    _putLog(day, DayLog(marks: log.marks, note: note.trim()));
  }

  void _putLog(DateTime day, DayLog log) {
    log.isEmpty ? data.logs.remove(day.key) : data.logs[day.key] = log;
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
    return _writing = _writing.then((_) => _storage.clear());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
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
