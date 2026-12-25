import 'package:hobby/data/day.dart';
import 'package:hobby/data/models.dart';
import 'package:hobby/data/storage.dart';

class MemoryStorage implements Storage {
  MemoryStorage([this.json]);
  Map<String, dynamic>? json;
  bool full = false;

  @override
  Future<T?> read<T>(T Function(Map<String, dynamic>) decode) async =>
      json == null ? null : decode(json!);

  @override
  Future<void> write(Map<String, Object?> json) async {
    if (full) throw const FormatException('disk full');
    this.json = Map.of(json);
  }

  @override
  Future<void> clear() async => json = null;
}

/// Six weeks of believable use, ending on [today].
AppData sampleData(DateTime today) {
  final data = AppData.fresh(today)
    ..onboarded = true
    ..startedOn = today.plusDays(-41);
  for (var i = 1; i < 42; i++) {
    if (i == 9 || i == 23) continue;
    final day = today.plusDays(-i);
    data.logs[day.key] = DayLog(
      marks: {
        for (final (n, h) in data.habits.indexed)
          h.id: i < 5 && i > 1 || (i * 7 + n * 3) % 5 != 0,
      },
      note: i == 1 ? 'Long day, still trained.' : '',
    );
  }
  for (var w = 1; w < 6; w++) {
    data.reviews[today.sunday.plusDays(-7 * w).key] = WeekReview(
      done: w != 3,
      saved: 1500 * w,
      answers: {
        ReviewField.win:
            'Closed the first paying customer and trained four '
            'times in week $w.',
      },
    );
  }
  data.commitments[1] = 'I will do ten minutes even on the worst days.';
  return data;
}
