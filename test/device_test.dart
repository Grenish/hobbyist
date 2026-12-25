import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hobby/data/day.dart';
import 'package:hobby/data/device.dart';
import 'package:hobby/data/models.dart';
import 'package:hobby/data/reminders.dart';
import 'package:hobby/data/stats.dart';
import 'package:hobby/data/store.dart';

import 'fakes.dart';

final today = DateTime.utc(2026, 12, 25); // A Friday.

AppData copy(AppData d) => AppData.fromJson(
  jsonDecode(jsonEncode(d.toJson())) as Map<String, dynamic>,
);

/// What a widget is given, and what the app itself makes of the same data.
Map<String, Object?> widgetCase(
  String name,
  AppData data, {
  Ticks ticks = const {},
  int later = 0,
}) {
  final day = today.plusDays(later);
  final truth = copy(data)..applyTicks(ticks, day);
  return {
    'name': name,
    'state': widgetState(data, today),
    'ticks': ticks,
    'day': day.key,
    'expect': {
      'onboarded': truth.onboarded,
      'streak': truth.currentStreak(day),
      'habits': [
        for (final h in truth.habitsOn(day))
          {'id': h.id, 'done': truth.logOn(day).marks[h.id] == true},
      ],
    },
  };
}

List<Map<String, Object?>> widgetCases() {
  AppData data({int perfectDays = 0, bool todayToo = false}) {
    final d = AppData.fresh(today)..onboarded = true;
    for (var i = todayToo ? 0 : 1; i <= perfectDays; i++) {
      for (final h in d.habits) {
        d.setMark(today.plusDays(-i), h.id, true);
      }
    }
    return d;
  }

  Map<String, bool?> all(bool? v) => {for (final h in starterHabits) h.id: v};
  final tomorrow = today.plusDays(1);

  return [
    widgetCase('before setup', AppData.fresh(today)),
    widgetCase('nothing yet', data(perfectDays: 3)),
    widgetCase(
      'some done, one missed',
      data()
        ..setMark(today, 'exercise', true)
        ..setMark(today, 'money', false),
    ),
    widgetCase('perfect', data(perfectDays: 3, todayToo: true)),
    widgetCase(
      'finished on the widget',
      data(perfectDays: 3),
      ticks: {today.key: all(true)},
    ),
    widgetCase(
      'one undone on the widget',
      data(perfectDays: 3, todayToo: true),
      ticks: {
        today.key: {'reading': null},
      },
    ),
    widgetCase(
      'the morning after a perfect day',
      data(perfectDays: 3, todayToo: true),
      later: 1,
    ),
    widgetCase('the morning after an open day', data(perfectDays: 3), later: 1),
    widgetCase(
      'two days on without a tick',
      data(perfectDays: 3, todayToo: true),
      later: 2,
    ),
    widgetCase(
      'three days on the widget only',
      data(perfectDays: 2),
      later: 2,
      ticks: {
        today.key: all(true),
        tomorrow.key: all(true),
        today.plusDays(2).key: {'exercise': true},
      },
    ),
    widgetCase(
      'a habit that starts today',
      data(perfectDays: 2)
        ..habits = [
          ...starterHabits,
          Habit(id: 'h1', name: 'Walk "the" dog', icon: 'walk', from: today),
        ],
    ),
    widgetCase(
      'a habit that ends tomorrow',
      data(perfectDays: 2)
        ..habits = [
          starterHabits.first.copyWith(until: tomorrow),
          ...starterHabits.skip(1),
        ],
      later: 1,
      ticks: {today.key: all(true), tomorrow.key: all(true)},
    ),
  ];
}

class FakeDevice extends Device {
  String? ticks;
  int published = 0;

  @override
  Future<void> publish(AppData data, DateTime today) async => published++;
  @override
  Future<String?> readTicks() async => ticks;
  @override
  Future<void> clearTicks(String seen) async {
    if (ticks == seen) ticks = null;
  }
}

void main() {
  // TodayStateTest.kt and tool/ios/check.swift read this file. After a change
  // here, write it again with UPDATE_CASES=1 flutter test test/device_test.dart
  test('the widget cases on file are what the app says', () {
    const pretty = JsonEncoder.withIndent('  ');
    final file = File('test/widget_cases.json');
    final cases = '${pretty.convert(widgetCases())}\n';
    if (Platform.environment['UPDATE_CASES'] == '1') {
      file.writeAsStringSync(cases);
    }
    expect(file.readAsStringSync(), cases);
  });

  group('ticks', () {
    test('are saved by the app, once', () async {
      final storage = MemoryStorage();
      final device = FakeDevice();
      final store = await Store.open(
        storage,
        device: device,
        now: () => DateTime(2026, 12, 25, 9),
      );
      device.ticks = addTick(
        addTick(null, today.key, 'exercise', true),
        today.key,
        'gone',
        true,
      );
      await store.sync();
      expect(store.data.logOn(today).marks, {'exercise': true});
      expect(storage.json!['logs'], contains(today.key));
      expect(device.ticks, isNull);
      expect(device.published, greaterThan(0));
      store.dispose();
    });

    test('wait when the phone is full', () async {
      final storage = MemoryStorage()..full = true;
      final device = FakeDevice()
        ..ticks = addTick(null, today.key, 'exercise', true);
      final store = await Store.open(
        storage,
        device: device,
        now: () => DateTime(2026, 12, 25, 9),
      );
      await store.sync();
      expect(device.ticks, isNotNull);
      store.dispose();
    });

    test('that make no sense are ignored', () {
      expect(decodeTicks('nonsense'), isEmpty);
      expect(decodeTicks('{"yesterday": {"exercise": true}}'), isEmpty);
      final data = AppData.fresh(today);
      final future = {
        today.plusDays(1).key: {'exercise': true},
      };
      expect(data.applyTicks(future, today), isFalse);
      expect(data.logs, isEmpty);
    });
  });

  group('reminders', () {
    AppData data(List<Reminder> reminders) => AppData.fresh(today)
      ..onboarded = true
      ..reminders = reminders;
    const evening = Reminder(id: 0, kind: ReminderKind.day, hour: 20);
    const exercise = Reminder(
      id: 1,
      kind: ReminderKind.habit,
      habitId: 'exercise',
      hour: 7,
      minute: 30,
      days: {1, 3, 5},
    );
    const review = Reminder(id: 2, kind: ReminderKind.review, hour: 18);
    final morning = DateTime(2026, 12, 25, 6);

    test('come at their time, on their days, soonest first', () {
      final all = nudges(data([evening, exercise, review]), morning);
      expect(all, hasLength(maxNudges));
      expect(
        [for (final n in all.take(6)) (n.reminder.id, n.at)],
        [
          (1, DateTime(2026, 12, 25, 7, 30)),
          (0, DateTime(2026, 12, 25, 20)),
          (0, DateTime(2026, 12, 26, 20)),
          (2, DateTime(2026, 12, 27, 18)),
          (0, DateTime(2026, 12, 27, 20)),
          (1, DateTime(2026, 12, 28, 7, 30)),
        ],
      );
      expect({for (final n in all) n.id}, hasLength(all.length));
      for (var i = 1; i < all.length; i++) {
        expect(all[i].at.isBefore(all[i - 1].at), isFalse);
      }
    });

    test('are not sent for what is already marked or past', () {
      DateTime first(AppData d, [DateTime? now]) =>
          nudges(d, now ?? morning).first.day;
      expect(first(data([exercise])), today);
      expect(
        first(data([exercise])..setMark(today, 'exercise', true)),
        DateTime.utc(2026, 12, 28),
      );
      expect(
        first(data([exercise]), DateTime(2026, 12, 25, 7, 30)),
        DateTime.utc(2026, 12, 28),
      );

      final whole = data([evening])..setMark(today, 'exercise', true);
      expect(first(whole), today);
      for (final h in whole.habits) {
        whole.setMark(today, h.id, h.id != 'money');
      }
      expect(first(whole), today.plusDays(1));

      final sunday = DateTime.utc(2026, 12, 27);
      final reviewed = data([review]);
      expect(first(reviewed), sunday);
      reviewed.reviews[sunday.key] = const WeekReview(done: true);
      expect(first(reviewed), sunday.plusDays(7));
    });

    test('stay quiet when off, before setup, or for a removed habit', () {
      expect(nudges(data([evening.copyWith(on: false)]), morning), isEmpty);
      expect(nudges(data([evening])..onboarded = false, morning), isEmpty);
      final d = data([exercise]);
      d.habits = [d.habits.first.copyWith(until: today), ...d.habits.skip(1)];
      expect(nudges(d, morning), isEmpty);
    });

    test('use the user’s own words', () {
      final d = data([]);
      expect(wordsFor(exercise, d).$1, 'Time for Exercise');
      expect(wordsFor(exercise.copyWith(message: 'Move!'), d), (
        'Exercise',
        'Move!',
      ));
    });

    test('are saved, and old saves without them still open', () {
      final d = data([exercise.copyWith(message: 'Move!', on: false)]);
      final back = copy(d).reminders.single;
      expect(back.toJson(), d.reminders.single.toJson());
      final old = d.toJson()..remove('reminders');
      expect(
        AppData.fromJson(jsonDecode(jsonEncode(old)) as Map<String, dynamic>)
            .reminders,
        isEmpty,
      );
    });

    test('go when their habit does', () async {
      final store = await Store.open(MemoryStorage());
      store.putReminder(exercise);
      store.putReminder(evening);
      expect(store.freeReminderId, 2);
      store.putReminder(evening.copyWith(hour: 21));
      expect(store.data.reminders.map((r) => r.hour), [7, 21]);
      store.removeHabit('exercise');
      expect(store.data.reminders.single.id, evening.id);
      store.dispose();
    });

    test('say their days plainly', () {
      String of(Set<int> days) => reminderDays(evening.copyWith(days: days));
      expect(of({1, 2, 3, 4, 5, 6, 7}), 'Every day');
      expect(of({5, 4, 3, 2, 1}), 'Weekdays');
      expect(of({7, 6}), 'Weekends');
      expect(of({2}), 'Tuesdays');
      expect(of({1, 3, 5}), 'Mon, Wed, Fri');
    });
  });
}
