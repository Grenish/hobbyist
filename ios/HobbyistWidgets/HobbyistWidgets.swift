import SwiftUI
import WidgetKit

@main
struct HobbyistWidgets: WidgetBundle {
  var body: some Widget {
    TodayWidget()
    SproutWidget()
  }
}

// The kinds are also in lib/phone.dart.
struct TodayWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "TodayWidget", provider: Days()) { entry in
      TodayView(state: entry.state)
        .containerBackground(Color(.secondarySystemGroupedBackground), for: .widget)
        .widgetURL(openApp)
    }
    .configurationDisplayName("Today")
    .description("Tick off today’s habits.")
    .supportedFamilies([.systemMedium, .systemLarge])
  }
}

struct SproutWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "SproutWidget", provider: Days()) { entry in
      SproutView(state: entry.state)
        .containerBackground(for: .widget) {
          LinearGradient(
            colors: entry.state.perfect
              ? [Color(hex: 0xFFE9A8), Color(hex: 0xFFB92E)]
              : [Color(hex: 0xCBB9FF), Color(hex: 0x9576FF)],
            startPoint: .top, endPoint: .bottom)
        }
        .widgetURL(openApp)
    }
    .configurationDisplayName("Sprout")
    .description("Cheers up as your day fills in.")
    .supportedFamilies([
      .systemSmall, .accessoryCircular, .accessoryRectangular, .accessoryInline,
    ])
  }
}

private let openApp = URL(string: "hobbyist://today?homeWidget")

struct Entry: TimelineEntry {
  let date: Date
  let state: TodayState
}

/// Today as it is now, then the empty list of tomorrow.
struct Days: TimelineProvider {
  func placeholder(in context: Context) -> Entry { Entry(date: .now, state: .example) }

  func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) {
    let state = Shared.state()
    completion(Entry(date: .now, state: context.isPreview && !state.started ? .example : state))
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
    let now = Date.now
    let midnight = Calendar.current.startOfDay(
      for: Calendar.current.date(byAdding: .day, value: 1, to: now)!)
    completion(
      Timeline(
        entries: [now, midnight].map { Entry(date: $0, state: Shared.state(on: Day.of($0))) },
        policy: .after(midnight.addingTimeInterval(60))))
  }
}

extension TodayState {
  /// For the widget gallery, before there is anything to show.
  static let example = TodayState(
    day: Day.of(.now),
    onboarded: true,
    habits: [
      Row(id: "1", name: "Exercise", icon: "exercise", done: true),
      Row(id: "2", name: "Skill (1 hr)", icon: "skill", done: true),
      Row(id: "3", name: "Reading (30 min)", icon: "book", done: true),
      Row(id: "4", name: "Money tracked", icon: "money", done: false),
      Row(id: "5", name: "Business (30 min)", icon: "business", done: false),
    ],
    streak: 4)
}
