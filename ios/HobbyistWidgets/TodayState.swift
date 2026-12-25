import Foundation

/// What the widgets show, worked out from what the app last saved
/// (`widgetState` in lib/data/device.dart) and the ticks made on widgets and
/// notifications since. The app may not have run today, so nothing here relies
/// on that.
///
/// TodayState.kt does the same on Android. Both are tested against
/// test/widget_cases.json.
struct TodayState {
  struct Row: Identifiable {
    let id: String
    let name: String
    let icon: String
    let done: Bool
  }

  let day: String
  let onboarded: Bool
  let habits: [Row]
  let streak: Int

  var done: Int { habits.filter(\.done).count }
  var total: Int { habits.count }
  var perfect: Bool { total > 0 && done == total }
  var started: Bool { onboarded && total > 0 }

  init(day: String, onboarded: Bool, habits: [Row], streak: Int) {
    self.day = day
    self.onboarded = onboarded
    self.habits = habits
    self.streak = streak
  }

  init(state: String?, ticks: String?, day: String) {
    let json = Self.parse(state)
    let saved = json["today"] as? String ?? day
    let savedMarks = json["marks"] as? [String: Any] ?? [:]
    let newer = Self.parse(ticks)
    let habits = json["habits"] as? [[String: Any]] ?? []

    // Days are written year first, so they sort as text.
    func active(_ on: String) -> [[String: Any]] {
      habits.filter { habit in
        (habit["from"] as? String).map { on >= $0 } ?? true
          && (habit["until"] as? String).map { on < $0 } ?? true
      }
    }
    func done(_ habit: [String: Any], _ on: String) -> Bool {
      let id = habit["id"] as? String ?? ""
      if let ticked = (newer[on] as? [String: Any])?[id] { return ticked as? Bool ?? false }
      return on == saved && savedMarks[id] as? Bool ?? false
    }
    func perfect(_ on: String) -> Bool {
      let habits = active(on)
      return !habits.isEmpty && habits.allSatisfy { done($0, on) }
    }

    // Back from today, or from yesterday while today is still open, to the day
    // the app last saved. It counted the days before that one.
    var streak = 0
    var on = perfect(day) ? day : Day.shift(day, by: -1)
    while on >= saved && perfect(on) {
      streak += 1
      on = Day.shift(on, by: -1)
    }
    if on < saved { streak += json["streak"] as? Int ?? 0 }

    self.init(
      day: day,
      onboarded: json["onboarded"] as? Bool ?? false,
      habits: active(day).map {
        Row(
          id: $0["id"] as? String ?? "",
          name: $0["name"] as? String ?? "",
          icon: $0["icon"] as? String ?? "star",
          done: done($0, day)
        )
      },
      streak: streak
    )
  }

  /// `ticks` with `habit` on `day` set to done, or back to blank.
  static func tick(_ ticks: String?, day: String, habit: String, done: Bool) -> String {
    var json = parse(ticks)
    var marks = json[day] as? [String: Any] ?? [:]
    marks[habit] = done ? true : NSNull()
    json[day] = marks
    guard let data = try? JSONSerialization.data(withJSONObject: json) else { return ticks ?? "{}" }
    return String(decoding: data, as: UTF8.self)
  }

  private static func parse(_ json: String?) -> [String: Any] {
    let data = Data((json ?? "{}").utf8)
    return (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
  }
}

/// Days as the app writes them: `2027-01-03`.
enum Day {
  static func of(_ date: Date) -> String {
    // Always our own calendar, whatever the phone is set to.
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = .current
    return key(calendar.dateComponents([.year, .month, .day], from: date))
  }

  static func shift(_ day: String, by days: Int) -> String {
    let parts = day.split(separator: "-").compactMap { Int($0) }
    guard parts.count == 3 else { return "" }
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "UTC")!
    let date = calendar.date(
      from: DateComponents(year: parts[0], month: parts[1], day: parts[2] + days))!
    return key(calendar.dateComponents([.year, .month, .day], from: date))
  }

  private static func key(_ c: DateComponents) -> String {
    func pad(_ n: Int, _ width: Int) -> String {
      let s = String(n)
      return String(repeating: "0", count: max(0, width - s.count)) + s
    }
    return "\(pad(c.year!, 4))-\(pad(c.month!, 2))-\(pad(c.day!, 2))"
  }
}
