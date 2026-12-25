/// Calendar days are UTC midnights, so adding days never trips over a
/// daylight-saving change.
library;

DateTime dayOf(DateTime t) => DateTime.utc(t.year, t.month, t.day);

extension DayMath on DateTime {
  DateTime plusDays(int n) => DateTime.utc(year, month, day + n);

  DateTime get monday => plusDays(1 - weekday);

  /// The Sunday that closes this day's week. A Sunday closes its own week.
  DateTime get sunday => plusDays(7 - weekday);

  /// `2027-01-03`: the storage key, which also sorts chronologically.
  String get key =>
      '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';
}

DateTime? parseDay(String key) {
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(key);
  if (m == null) return null;
  final d = DateTime.utc(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!));
  return d.key == key ? d : null;
}

int daysInMonth(int year, int month) => DateTime.utc(year, month + 1, 0).day;

int sundaysInYear(int year) {
  var n = 0;
  for (var d = DateTime.utc(year).sunday; d.year == year; d = d.plusDays(7)) {
    n++;
  }
  return n;
}

const months = [
  'January', 'February', 'March', 'April', 'May', 'June', 'July', //
  'August', 'September', 'October', 'November', 'December',
];
const weekdays = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday', //
];

String monthShort(int m) => months[m - 1].substring(0, 3);
String weekdayShort(DateTime d) => weekdays[d.weekday - 1].substring(0, 3);

/// `3 Jan`
String shortDate(DateTime d) => '${d.day} ${monthShort(d.month)}';

/// `Sunday, 3 January`
String longDate(DateTime d) =>
    '${weekdays[d.weekday - 1]}, ${d.day} ${months[d.month - 1]}';

/// `28 Dec to 3 Jan`, for the week ending on [sunday].
String weekRange(DateTime sunday) =>
    '${shortDate(sunday.monday)} to ${shortDate(sunday)}';
