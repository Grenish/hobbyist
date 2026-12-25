// Checks the widgets' own arithmetic against the app's, on a Mac:
//
//   swiftc -parse-as-library tool/ios/check.swift ios/HobbyistWidgets/TodayState.swift -o check
//   ./check test/widget_cases.json

import Foundation

@main
struct Check {
  static func main() throws {
    let file = URL(fileURLWithPath: CommandLine.arguments[1])
    let cases = try JSONSerialization.jsonObject(with: Data(contentsOf: file)) as! [[String: Any]]
    precondition(cases.count == 12, "expected 12 cases, found \(cases.count)")

    func text(_ json: Any?) throws -> String {
      String(decoding: try JSONSerialization.data(withJSONObject: json!), as: UTF8.self)
    }
    for c in cases {
      let name = c["name"] as! String
      let expect = c["expect"] as! [String: Any]
      let state = TodayState(
        state: try text(c["state"]), ticks: try text(c["ticks"]), day: c["day"] as! String)
      let habits = expect["habits"] as! [[String: Any]]
      precondition(state.onboarded == expect["onboarded"] as! Bool, name)
      precondition(state.streak == expect["streak"] as! Int, "\(name): streak \(state.streak)")
      precondition(state.habits.map(\.id) == habits.map { $0["id"] as! String }, name)
      precondition(state.habits.map(\.done) == habits.map { $0["done"] as! Bool }, name)
    }

    let day = "2026-12-25"
    var ticks = TodayState.tick(nil, day: day, habit: "exercise", done: true)
    ticks = TodayState.tick(ticks, day: day, habit: "money", done: true)
    ticks = TodayState.tick(ticks, day: day, habit: "exercise", done: false)
    let marks =
      (try JSONSerialization.jsonObject(with: Data(ticks.utf8)) as! [String: Any])[day]
      as! [String: Any]
    precondition(marks["exercise"] is NSNull)
    precondition(marks["money"] as? Bool == true)

    precondition(!TodayState(state: "nonsense", ticks: nil, day: day).started)
    precondition(Day.shift("2027-01-01", by: -1) == "2026-12-31")
    precondition(Day.shift("2028-02-28", by: 1) == "2028-02-29")
    print("\(cases.count) cases agree")
  }
}
