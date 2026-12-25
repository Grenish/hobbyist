import SwiftUI
import WidgetKit

// MARK: Today

struct TodayView: View {
  let state: TodayState
  @Environment(\.widgetFamily) private var family

  var body: some View {
    if !state.started {
      StartView()
    } else if family == .systemLarge {
      LargeView(state: state)
    } else {
      MediumView(state: state)
    }
  }
}

private struct StartView: View {
  var body: some View {
    HStack(spacing: 16) {
      Sprout(mood: "SproutWave")
      VStack(alignment: .leading, spacing: 2) {
        Text("Hello").font(.title2.bold())
        Text("Set up your habits in Hobbyist.")
          .font(.subheadline)
          .foregroundStyle(.secondary)
      }
      Spacer(minLength: 0)
    }
  }
}

/// The score and Sprout, next to a button for every habit.
private struct MediumView: View {
  let state: TodayState

  var body: some View {
    HStack(spacing: 14) {
      VStack(alignment: .leading, spacing: 0) {
        Text(state.score)
          .font(.title2.bold())
          .fontDesign(.rounded)
          .contentTransition(.numericText())
        Text(state.line)
          .font(.caption)
          .foregroundStyle(.secondary)
          .lineLimit(1)
          .minimumScaleFactor(0.8)
        Sprout(mood: state.mood)
          .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
          .padding(.top, 4)
      }
      .frame(width: 84)

      VStack(spacing: 8) {
        ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
          HStack(alignment: .top, spacing: 6) {
            ForEach(row) { HabitButton(habit: $0, day: state.day) }
            // Keeps the columns of a shorter second line under the first.
            ForEach(row.count..<rows[0].count, id: \.self) { _ in
              Color.clear.frame(maxWidth: .infinity, maxHeight: 1)
            }
          }
        }
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
  }

  /// One line of up to three habits, else two lines.
  private var rows: [[TodayState.Row]] {
    let first = state.total <= 3 ? state.total : (state.total + 1) / 2
    return [Array(state.habits.prefix(first)), Array(state.habits.dropFirst(first))]
      .filter { !$0.isEmpty }
  }
}

private struct HabitButton: View {
  let habit: TodayState.Row
  let day: String
  @Environment(\.widgetRenderingMode) private var mode

  var body: some View {
    Button(intent: TickIntent(habit: habit.id, day: day)) {
      VStack(spacing: 3) {
        Image(systemName: habit.done ? "checkmark" : habit.symbol)
          .font(.system(size: 17, weight: .semibold))
          .foregroundStyle(ink)
          .frame(width: 42, height: 42)
          .background(fill, in: .circle)
        Text(shortName)
          .font(.system(size: 10, weight: .medium))
          .foregroundStyle(habit.done ? .secondary : .primary)
          .lineLimit(1)
          .minimumScaleFactor(0.8)
      }
      .frame(maxWidth: .infinity)
      .contentShape(.rect)
    }
    .buttonStyle(.plain)
    .accessibilityLabel(habit.name)
    .accessibilityValue(habit.done ? "Done" : "Not done")
  }

  /// "Reading (30 min)" does not fit under a button, "Reading" does.
  private var shortName: String {
    let short = habit.name.replacingOccurrences(
      of: #"\s*\([^)]*\)$"#, with: "", options: .regularExpression)
    return short.isEmpty ? habit.name : short
  }

  // A tinted home screen paints everything in one colour, so there only the
  // strength can tell done from not done.
  private var ink: Color {
    if mode != .fullColor { return .primary }
    return habit.done ? .onDone : .accentBlue
  }
  private var fill: Color {
    if mode != .fullColor { return .primary.opacity(habit.done ? 0.4 : 0.12) }
    return habit.done ? .doneGreen : .accentBlue.opacity(0.14)
  }
}

/// The whole list, with names.
private struct LargeView: View {
  let state: TodayState

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      HStack(alignment: .bottom) {
        VStack(alignment: .leading, spacing: 0) {
          Text(state.perfect ? "Perfect day" : "Today").font(.title2.bold())
          Text(state.count)
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
        }
        Spacer(minLength: 8)
        Sprout(mood: state.mood).frame(width: 64, height: 60)
      }
      VStack(spacing: 5) {
        ForEach(state.habits) { HabitRow(habit: $0, day: state.day) }
      }
      .frame(maxHeight: .infinity, alignment: .top)
    }
  }
}

private struct HabitRow: View {
  let habit: TodayState.Row
  let day: String
  @Environment(\.widgetRenderingMode) private var mode

  var body: some View {
    Button(intent: TickIntent(habit: habit.id, day: day)) {
      HStack(spacing: 12) {
        Image(systemName: habit.symbol)
          .font(.system(size: 15, weight: .medium))
          .foregroundStyle(color)
          .frame(width: 24)
        Text(habit.name)
          .font(.subheadline.weight(.medium))
          .lineLimit(1)
        Spacer(minLength: 0)
        Image(systemName: habit.done ? "checkmark.circle.fill" : "circle")
          .font(.system(size: 21))
          .foregroundStyle(habit.done ? AnyShapeStyle(color) : AnyShapeStyle(.tertiary))
      }
      .padding(.horizontal, 12)
      .frame(maxWidth: .infinity, maxHeight: 52)
      .background(color.opacity(habit.done ? 0.18 : 0.08), in: .rect(cornerRadius: 13))
      .contentShape(.rect)
    }
    .buttonStyle(.plain)
    .accessibilityLabel(habit.name)
    .accessibilityValue(habit.done ? "Done" : "Not done")
  }

  private var color: Color {
    if mode != .fullColor { return .primary }
    return habit.done ? .doneGreen : .accentBlue
  }
}

// MARK: Sprout

struct SproutView: View {
  let state: TodayState
  @Environment(\.widgetFamily) private var family

  var body: some View {
    switch family {
    case .accessoryCircular: circular
    case .accessoryRectangular: rectangular
    case .accessoryInline:
      Label(state.started ? state.count : "Hobbyist", systemImage: "leaf.fill")
    default: small
    }
  }

  private var small: some View {
    let ink = Color(hex: state.perfect ? 0x3D2E00 : 0x2A1B5E)
    return VStack(alignment: .leading, spacing: 0) {
      Text(state.started ? state.score : "Hello")
        .font(.title.bold())
        .fontDesign(.rounded)
        .contentTransition(.numericText())
      Text(state.started ? state.line : "Tap to begin")
        .font(.footnote.weight(.semibold))
        .lineLimit(1)
        .minimumScaleFactor(0.8)
      Sprout(mood: state.mood)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        .padding(.top, 4)
    }
    .foregroundStyle(ink)
    .accessibilityElement(children: .combine)
  }

  private var circular: some View {
    Gauge(value: Double(state.done), in: 0...Double(max(state.total, 1))) {
      Image(systemName: "leaf.fill")
    } currentValueLabel: {
      Text("\(state.done)")
    }
    .gaugeStyle(.accessoryCircular)
    .accessibilityLabel(state.count)
  }

  private var rectangular: some View {
    VStack(alignment: .leading, spacing: 2) {
      Label(state.started ? state.line : "Hobbyist", systemImage: "leaf.fill")
        .font(.headline)
        .widgetAccentable()
      Text(state.started ? "\(state.done) of \(state.total) done" : "Tap to begin")
      Gauge(value: Double(state.done), in: 0...Double(max(state.total, 1))) { EmptyView() }
        .gaugeStyle(.accessoryLinearCapacity)
    }
    .accessibilityElement(children: .combine)
  }
}

// MARK: Pieces

private struct Sprout: View {
  let mood: String

  var body: some View {
    let image = Image(mood).resizable()
    Group {
      // Keeps its colours on a tinted home screen.
      if #available(iOS 18.0, *) {
        image.widgetAccentedRenderingMode(.fullColor)
      } else {
        image
      }
    }
    .scaledToFit()
    .accessibilityHidden(true)
  }
}

extension TodayState {
  var score: String { "\(done)/\(total)" }

  /// Happier the more is done.
  var mood: String {
    if perfect { return "SproutCool" }
    return done > 0 || !started ? "SproutWave" : "SproutRead"
  }

  var line: String {
    if streak >= 2 { return "\(streak) perfect days" }
    if perfect { return "Perfect day" }
    return done == 0 ? "Nothing yet" : "\(total - done) to go"
  }

  var count: String {
    let count = "\(done) of \(total) done"
    return streak < 2 ? count : "\(count), \(streak) perfect days"
  }
}

extension TodayState.Row {
  var symbol: String {
    switch icon {
    case "exercise": "dumbbell.fill"
    case "walk": "figure.walk"
    case "heart": "heart.fill"
    case "sleep": "moon.fill"
    case "water": "drop.fill"
    case "food": "fork.knife"
    case "book": "book.fill"
    case "skill": "graduationcap.fill"
    case "write": "pencil"
    case "code": "chevron.left.forwardslash.chevron.right"
    case "music": "music.note"
    case "art": "paintpalette.fill"
    case "money": "banknote.fill"
    case "business": "storefront.fill"
    case "people": "person.2.fill"
    default: "star.fill"
    }
  }
}

extension Color {
  init(hex: UInt32) {
    self.init(
      red: Double(hex >> 16 & 0xFF) / 255,
      green: Double(hex >> 8 & 0xFF) / 255,
      blue: Double(hex & 0xFF) / 255)
  }

  private static func pair(_ light: UInt32, _ dark: UInt32) -> Color {
    Color(uiColor: UIColor { UIColor(Color(hex: $0.userInterfaceStyle == .dark ? dark : light)) })
  }

  // The same as lib/ios/theme.dart.
  static let accentBlue = pair(0x2A5F9E, 0x7DB4F5)
  static let doneGreen = pair(0x1F8A4C, 0x43C478)
  static let onDone = pair(0xFFFFFF, 0x00210D)
}
