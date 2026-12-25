import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hobby/data/day.dart';
import 'package:hobby/data/models.dart';
import 'package:hobby/data/stats.dart';
import 'package:hobby/data/storage.dart';
import 'package:hobby/data/store.dart';

import 'fakes.dart';

final jan1 = DateTime.utc(2027);

DayLog log(int done, {int of = 5}) => DayLog(
  marks: {
    for (final (i, h) in starterHabits.indexed)
      if (i < of) h.id: i < done,
  },
);

AppData year2027(Map<int, DayLog> days) {
  final data = AppData.fresh(jan1);
  days.forEach((d, l) => data.logs[jan1.plusDays(d - 1).key] = l);
  return data;
}

void main() {
  group('days', () {
    test('weeks close on Sunday, like the Weekly Review sheet', () {
      expect(jan1.sunday, DateTime.utc(2027, 1, 3));
      expect(DateTime.utc(2027, 1, 3).sunday, DateTime.utc(2027, 1, 3));
      expect(DateTime.utc(2027, 1, 4).sunday, DateTime.utc(2027, 1, 10));
      expect(sundaysInYear(2027), 52);
      expect(sundaysInYear(2023), 53);
    });
    test('keys round trip and reject nonsense', () {
      expect(parseDay('2027-01-03'), DateTime.utc(2027, 1, 3));
      expect(parseDay('2027-02-30'), isNull);
      expect(parseDay('soon'), isNull);
    });
  });

  group('dashboard formulas', () {
    test('a year with nothing in it is all zeros', () {
      final s = year2027({}).yearStats(2027, jan1);
      expect([s.logged, s.average, s.perfect, s.bestStreak], [0, 0, 0, 0]);
      expect(s.habits.map((h) => h.rate), everyElement(0));
    });

    test('averages count logged days only', () {
      final data = year2027({1: log(5), 2: log(0), 4: log(3), 40: log(4)});
      final s = data.yearStats(2027, jan1.plusDays(60));
      expect(s.logged, 4);
      expect(s.average, closeTo((1 + 0 + .6 + .8) / 4, 1e-9));
      expect(s.months[0].logged, 3);
      expect(s.months[0].average, closeTo(1.6 / 3, 1e-9));
      expect(s.months[1].average, closeTo(.8, 1e-9));
      expect(s.habits.first.done, 3);
      expect(s.habits.first.rate, .75);
    });

    test(
      'a blank among answers counts as not done; a note alone is no log',
      () {
        final data = year2027({1: log(2, of: 2)});
        data.logs[jan1.plusDays(1).key] = const DayLog(note: 'hi');
        final s = data.yearStats(2027, jan1.plusDays(5));
        expect(s.logged, 1);
        expect(s.average, .4);
      },
    );

    test('a streak breaks on a partial day and on a gap', () {
      final data = year2027({
        1: log(5), 2: log(5), 3: log(4), //
        4: log(5), 5: log(5), 6: log(5), 8: log(5),
      });
      final s = data.yearStats(2027, jan1.plusDays(10));
      expect(s.bestStreak, 3);
      expect(s.perfect, 6);
    });

    test('today does not break the current streak until it is over', () {
      final data = year2027({1: log(5), 2: log(5)});
      expect(data.currentStreak(jan1.plusDays(1)), 2);
      expect(data.currentStreak(jan1.plusDays(2)), 2);
      expect(data.currentStreak(jan1.plusDays(3)), 0);
    });

    test('money and reviews total by year', () {
      final data = year2027({});
      data.reviews['2027-01-03'] = const WeekReview(done: true, saved: 1200);
      data.reviews['2027-01-10'] = const WeekReview(saved: 300);
      data.reviews['2026-12-27'] = const WeekReview(done: true, saved: 9);
      final s = data.yearStats(2027, jan1);
      expect((s.saved, s.reviewsDone, s.reviewsTotal), (1500, 1, 52));
      expect(data.firstYear, 2026);
    });

    test('money is grouped like the sheet', () {
      expect(money('₹', 0), '₹0');
      expect(money('₹', 1000), '₹1,000');
      expect(money('₹', 1234567), '₹1,234,567');
    });
  });

  group('store', () {
    late MemoryStorage disk;
    late DateTime now;
    late Store store;
    setUp(() async {
      disk = MemoryStorage();
      now = DateTime(2027, 1, 6, 22);
      store = await Store.open(disk, now: () => now);
    });

    test('everything survives a restart', () async {
      store.finishOnboarding();
      store.mark(store.today, 'exercise', true);
      store.mark(store.today, 'skill', false);
      store.setNote(store.today, ' Good ');
      store.setAnswer(store.today.sunday, ReviewField.win, 'Shipped');
      store.setSaved(store.today.sunday, '2500');
      store.setCommitment(3, 'One hour');
      store.setCurrency(r'$');
      store.setLook(Look.dark);
      await store.flush();

      final json = jsonDecode(jsonEncode(disk.json)) as Map<String, dynamic>;
      final again = await Store.open(MemoryStorage(json), now: () => now);
      expect(again.data.toJson(), store.data.toJson());
      expect(again.data.logOn(store.today).note, 'Good');
      expect(again.data.logOn(store.today).marks, {
        'exercise': true,
        'skill': false,
      });
      expect(again.data.reviewFor(store.today.sunday).saved, 2500);
    });

    test('clearing a mark leaves no trace', () {
      store.mark(store.today, 'exercise', true);
      store.mark(store.today, 'exercise', null);
      expect(store.data.logs, isEmpty);
    });

    test('changing habits never rewrites past scores', () {
      store.finishOnboarding();
      final past = store.today.plusDays(-1);
      for (final h in store.habits) {
        store.mark(past, h.id, true);
      }
      store.addHabit('Piano', 'music');
      expect(store.data.scoreOn(past).perfect, isTrue);
      expect(store.data.scoreOn(store.today).total, 6);
      store.removeHabit('exercise');
      expect(store.data.scoreOn(past).done, 5);
      expect(store.habits.map((h) => h.id), isNot(contains('exercise')));
    });

    test('the open app moves on at midnight, but not off a past day', () {
      now = DateTime(2027, 1, 7, 6);
      store.refreshToday();
      expect(store.selected, DateTime.utc(2027, 1, 7));
      store.select(DateTime.utc(2027, 1, 2));
      now = DateTime(2027, 1, 8, 6);
      store.refreshToday();
      expect(store.selected, DateTime.utc(2027, 1, 2));
      store.select(DateTime.utc(2027, 1, 20));
      expect(store.selected, DateTime.utc(2027, 1, 2), reason: 'future');
    });

    test('a failed save is reported, then clears', () async {
      disk.full = true;
      store.setCurrency('€');
      await store.flush();
      expect(store.saveFailed, isTrue);
      disk.full = false;
      store.setCurrency('£');
      await store.flush();
      expect(store.saveFailed, isFalse);
      expect(disk.json!['currency'], '£');
    });

    test('erasing removes the saved copy', () async {
      store.finishOnboarding();
      await store.flush();
      await store.eraseEverything();
      expect(disk.json, isNull);
      expect(store.data.onboarded, isFalse);
    });
  });

  group('file storage', () {
    late Directory dir;
    late FileStorage files;
    setUp(() {
      dir = Directory.systemTemp.createTempSync('hobbyist');
      files = FileStorage(dir);
    });
    tearDown(() => dir.deleteSync(recursive: true));

    Map<String, dynamic> same(Map<String, dynamic> j) => j;

    test('reads back the last write', () async {
      expect(await files.read(same), isNull);
      await files.write({'n': 1});
      await files.write({'n': 2});
      expect(await files.read(same), {'n': 2});
    });

    test('falls back to the previous save and keeps the damaged one', () async {
      await files.write({'n': 1});
      await files.write({'n': 2});
      File('${dir.path}/hobbyist.json').writeAsStringSync('{"n":');
      expect(await files.read(same), {'n': 1});
      expect(File('${dir.path}/hobbyist.json.damaged').existsSync(), isTrue);
    });

    test('clear leaves nothing behind', () async {
      await files.write({'n': 1});
      await files.write({'n': 2});
      await files.clear();
      expect(dir.listSync(), isEmpty);
    });
  });

  test('the streak line fits the day being looked at', () {
    final today = DateTime.utc(2027, 3, 10);
    AppData days(Map<int, bool> perfect) => AppData(
      habits: starterHabits,
      startedOn: DateTime.utc(2027, 3, 1),
      logs: {
        for (final MapEntry(:key, :value) in perfect.entries)
          DateTime.utc(2027, 3, key).key: DayLog(
            marks: {
              for (final h in starterHabits) h.id: value || h.id != 'exercise',
            },
          ),
      },
    );
    final data = days({6: true, 7: true, 8: true, 9: false});
    String? line(int day) =>
        streakLine(data, DateTime.utc(2027, 3, day), today);
    expect(line(10), 'Finish every habit to start a streak.');
    expect(line(9), isNull);
    expect(line(8), '3 perfect days in a row.');
    expect(line(6), isNull);
  });
}
