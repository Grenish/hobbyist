import 'dart:convert';

import 'day.dart';
import 'models.dart';
import 'stats.dart';

/// The parts of the phone outside the app: home screen widgets and
/// notifications. This one does nothing, for tests.
class Device {
  const Device();

  /// Brings the widgets and the scheduled notifications up to date.
  Future<void> publish(AppData data, DateTime today) async {}

  /// Habits ticked outside the app since the last [clearTicks], as [Ticks]
  /// JSON.
  Future<String?> readTicks() async => null;

  /// Forgets them, unless there are more than were [seen].
  Future<void> clearTicks(String seen) async {}

  Future<bool> canNotify() async => false;

  /// Shows the system's question, if it can still be asked.
  Future<bool> askToNotify() async => false;
  Future<void> openNotificationSettings() async {}

  /// Whether reminders come on the minute. Android holds them back by up to an
  /// hour unless the user allows the app exact alarms.
  Future<bool> isPunctual() async => true;
  Future<void> askToBePunctual() async {}

  /// Whether the launcher can add a widget for the user.
  Future<bool> canPinWidgets() async => false;
  Future<void> pinWidget(PhoneWidget widget) async {}
}

enum PhoneWidget { today, sprout }

/// Everything the widgets need to draw themselves, on this day and any later
/// one. They work the rest out: see TodayState in Kotlin and in Swift.
Map<String, Object?> widgetState(AppData data, DateTime today) => {
  'today': today.key,
  'onboarded': data.onboarded,
  'habits': [
    for (final h in data.habits)
      if (h.until == null || h.until!.isAfter(today)) h.toJson(),
  ],
  'marks': data.logOn(today).marks,
  // Perfect days in a row up to and including yesterday.
  'streak': data.currentStreak(today) - (data.scoreOn(today).perfect ? 1 : 0),
};

/// Marks made outside the app: day, then habit, then done (true), missed
/// (false) or blank (null).
typedef Ticks = Map<String, Map<String, bool?>>;

Ticks decodeTicks(String? json) {
  try {
    return {
      for (final e in (jsonDecode(json ?? '{}') as Map).entries)
        if (parseDay(e.key as String) != null)
          e.key as String: Map<String, bool?>.from(e.value as Map),
    };
  } on Object {
    return {};
  }
}

/// [json] with one more tick in it.
String addTick(String? json, String day, String habitId, bool? value) {
  final ticks = decodeTicks(json);
  (ticks[day] ??= {})[habitId] = value;
  return jsonEncode(ticks);
}

extension ApplyTicks on AppData {
  /// Returns whether anything changed.
  bool applyTicks(Ticks ticks, DateTime today) {
    var changed = false;
    for (final e in ticks.entries) {
      final day = parseDay(e.key)!;
      if (day.isAfter(today)) continue;
      for (final h in habitsOn(day)) {
        if (!e.value.containsKey(h.id)) continue;
        final value = e.value[h.id];
        if (logOn(day).marks[h.id] == value) continue;
        setMark(day, h.id, value);
        changed = true;
      }
    }
    return changed;
  }
}
