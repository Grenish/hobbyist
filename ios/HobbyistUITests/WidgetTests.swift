import XCTest

/// Puts the widgets on a simulator's Home Screen, ticks a habit there and looks
/// for it in the app. CI keeps the pictures, as nobody here has an iPhone.
final class WidgetTests: XCTestCase {
  private let app = XCUIApplication(bundleIdentifier: "com.grenish.hobbyist")
  private let home = XCUIApplication(bundleIdentifier: "com.apple.springboard")

  override func setUp() {
    continueAfterFailure = false
  }

  func testWidgets() throws {
    app.launch()
    XCTAssert(app.wait(for: .runningForeground, timeout: 30))
    sleep(5)
    picture("app-today")
    for tab in ["Progress", "Reviews", "Today"] {
      app.descendants(matching: .any)
        .matching(NSPredicate(format: "label BEGINSWITH %@", tab)).allElementsBoundByIndex
        .last { $0.isHittable }?.tap()
      sleep(2)
      if tab != "Today" { picture("app-\(tab.lowercased())") }
    }
    // The other test may have ticked one already.
    let left = shows("4 to go") ? "3 to go" : "4 to go"
    XCUIDevice.shared.press(.home)
    sleep(2)

    // In the gallery: Today medium, Today large, Sprout small.
    try add(page: 0, named: "medium")
    try add(page: 2, named: "small")
    stopEditing()
    picture("home-before")

    let habit = home.buttons["Exercise"].firstMatch
    XCTAssert(habit.waitForExistence(timeout: 10), home.debugDescription)
    XCTAssertEqual(habit.value as? String, "Not done")
    habit.tap()
    let done = NSPredicate(format: "value == 'Done'")
    wait(for: [expectation(for: done, evaluatedWith: habit)], timeout: 20)
    sleep(2)
    picture("home-after")

    app.activate()
    sleep(4)
    picture("app-after")
    XCTAssert(shows(left), app.debugDescription)

    XCUIDevice.shared.press(.home)
    sleep(2)
    try add(page: 1, named: "large")
    stopEditing()
    picture("home-large")
  }

  /// Switches the reminder of tool/ios/seed.py on, waits for it and answers it
  /// with Done.
  func testReminder() throws {
    app.launch()
    XCTAssert(app.wait(for: .runningForeground, timeout: 30))
    sleep(4)
    let settings = app.buttons["Settings"].firstMatch
    XCTAssert(settings.waitForExistence(timeout: 20), app.debugDescription)
    settings.tap()
    sleep(2)
    app.swipeUp()
    sleep(2)
    picture("app-settings")
    app.buttons["Add a reminder"].firstMatch.tap()
    sleep(2)
    picture("app-new-reminder")
    app.buttons["Back"].firstMatch.tap()
    sleep(2)
    let toggle = app.switches["Reading (30 min)"].firstMatch
    XCTAssert(toggle.waitForExistence(timeout: 10), app.debugDescription)
    toggle.tap()
    let allow = home.buttons["Allow"].firstMatch
    XCTAssert(allow.waitForExistence(timeout: 10), home.debugDescription)
    picture("permission")
    allow.tap()
    sleep(2)
    XCUIDevice.shared.press(.home)
    sleep(1)
    // Away from the page that shows the icon of this test.
    home.swipeRight()

    let banner = home.descendants(matching: .any)
      .containing(NSPredicate(format: "label CONTAINS 'One chapter before bed'")).firstMatch
    XCTAssert(banner.waitForExistence(timeout: 420), home.debugDescription)
    picture("reminder")
    banner.press(forDuration: 1.5)
    let done = home.buttons["Done"].firstMatch
    XCTAssert(done.waitForExistence(timeout: 10), home.debugDescription)
    picture("reminder-open")
    done.tap()
    sleep(3)

    app.activate()
    sleep(4)
    picture("app-after-done")
  }

  /// Adds the widget on one page of our entry in the widget gallery. Leaves the
  /// Home Screen in its editing mode, where the next one can be added.
  private func add(page: Int, named name: String) throws {
    if !home.buttons["Edit"].exists {
      home.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.6)).press(forDuration: 2)
      // The menu of the icon or widget that was there.
      let menu = home.buttons["Edit Home Screen"].firstMatch
      if menu.waitForExistence(timeout: 2) { menu.tap() }
    }
    let edit = home.buttons["Edit"].firstMatch
    XCTAssert(edit.waitForExistence(timeout: 10), home.debugDescription)
    edit.tap()
    let addWidget = home.buttons["Add Widget"].firstMatch
    XCTAssert(addWidget.waitForExistence(timeout: 5), home.debugDescription)
    addWidget.tap()

    let search = home.searchFields.firstMatch
    XCTAssert(search.waitForExistence(timeout: 15), home.debugDescription)
    search.tap()
    search.typeText("Hobbyist")
    let entry = home.collectionViews.cells
      .containing(NSPredicate(format: "label CONTAINS 'Hobbyist'")).firstMatch
    XCTAssert(entry.waitForExistence(timeout: 10), home.debugDescription)
    entry.tap()
    sleep(2)
    for _ in 0..<page {
      home.swipeLeft()
      sleep(1)
    }
    picture("gallery-\(name)")
    let confirm = home.buttons.containing(NSPredicate(format: "label CONTAINS 'Add Widget'"))
      .allElementsBoundByIndex.last { $0.isHittable }
    XCTAssertNotNil(confirm, home.debugDescription)
    confirm?.tap()
    sleep(2)
  }

  private func stopEditing() {
    if home.buttons["Done"].exists { home.buttons["Done"].firstMatch.tap() }
    sleep(2)
  }

  private func shows(_ text: String) -> Bool {
    app.descendants(matching: .any)
      .matching(NSPredicate(format: "label CONTAINS %@", text))
      .firstMatch.waitForExistence(timeout: 10)
  }

  private func picture(_ name: String) {
    let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
    shot.name = name
    shot.lifetime = .keepAlways
    add(shot)
  }
}
