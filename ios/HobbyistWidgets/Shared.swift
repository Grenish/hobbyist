import AppIntents
import Foundation
import UserNotifications
import WidgetKit

/// The storage the app and its widgets share. Part of both targets. The names
/// are also in lib/phone.dart.
enum Shared {
  /// Not shared if the app was signed without its app group. The widgets then
  /// stay at their first screen.
  private static let defaults = UserDefaults(suiteName: "group.com.grenish.hobbyist")

  static func state(on day: String = Day.of(Date())) -> TodayState {
    TodayState(
      state: defaults?.string(forKey: "state"),
      ticks: defaults?.string(forKey: "ticks"),
      day: day
    )
  }

  static func tick(_ habit: String, on day: String, done: Bool) {
    let ticks = TodayState.tick(
      defaults?.string(forKey: "ticks"), day: day, habit: habit, done: done)
    defaults?.set(ticks, forKey: "ticks")
  }

  /// Takes back today's reminders for what is done by now.
  static func clearReminders() async {
    let today = state()
    let done = Set(today.habits.filter(\.done).map(\.id))
    let center = UNUserNotificationCenter.current()
    let settled = await center.pendingNotificationRequests().filter { request in
      guard let about = Reminder(request.content), about.day == today.day else { return false }
      switch about.kind {
      case "habit": return done.contains(about.habit ?? "")
      case "day": return today.perfect
      default: return false
      }
    }
    center.removePendingNotificationRequests(withIdentifiers: settled.map(\.identifier))
  }
}

/// What lib/phone.dart puts into each notification.
struct Reminder: Decodable {
  let kind: String
  let day: String
  let habit: String?

  init?(_ content: UNNotificationContent) {
    guard let payload = content.userInfo["payload"] as? String,
      let read = try? JSONDecoder().decode(Reminder.self, from: Data(payload.utf8))
    else { return nil }
    self = read
  }
}

/// Ticks a habit from a widget, or takes the tick back.
@available(iOS 17.0, *)
struct TickIntent: AppIntent {
  static let title: LocalizedStringResource = "Tick a habit"
  static let isDiscoverable = false

  @Parameter(title: "Habit") var habit: String
  @Parameter(title: "Day") var day: String

  init() {}
  init(habit: String, day: String) {
    self.habit = habit
    self.day = day
  }

  func perform() async throws -> some IntentResult {
    let today = Shared.state()
    // Left over from yesterday's widget: only draw today's.
    if day == today.day, let row = today.habits.first(where: { $0.id == habit }) {
      Shared.tick(habit, on: day, done: !row.done)
      await Shared.clearReminders()
    }
    WidgetCenter.shared.reloadAllTimelines()
    return .result()
  }
}

/// Runs the intent in the app's process, in the background. Only there can it
/// reach the app's reminders.
@available(iOS 17.0, *)
@available(iOSApplicationExtension, unavailable)
extension TickIntent: ForegroundContinuableIntent {}
