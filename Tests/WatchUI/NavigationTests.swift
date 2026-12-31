import XCTest

final class NavigationTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
    }

    private func launch(_ fixture: String = "empty", largeText: Bool = false) {
        app = XCUIApplication()
        app.launchEnvironment["LULIE_UI_TEST_SESSION"] = UUID().uuidString
        app.launchEnvironment["LULIE_UI_TEST_FIXTURE"] = fixture
        if largeText { app.launchEnvironment["LULIE_PREVIEW_LARGE_TEXT"] = "1" }
        app.launch()
    }

    private func tap(_ label: String, file: StaticString = #filePath, line: UInt = #line) {
        let matches = app.buttons.matching(identifier: label)
        XCTAssertTrue(matches.firstMatch.waitForExistence(timeout: 5), "Missing button: \(label)\n\(app.debugDescription)", file: file, line: line)
        var previousDirection: Bool?
        var distance: CGFloat = 0.25
        for _ in 0..<40 {
            // Confirmation sheets can retain a same-named button underneath.
            if let visible = matches.allElementsBoundByIndex.first(where: { $0.isHittable }) {
                visible.tap()
                return
            }
            let button = matches.allElementsBoundByIndex.last ?? matches.firstMatch
            let above = button.frame.midY < app.navigationBars.firstMatch.frame.maxY
            if let previousDirection, previousDirection != above { distance = max(0.06, distance / 2) }
            previousDirection = above
            let startY: CGFloat = above ? 0.45 : 0.75
            let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: startY))
            let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: startY + (above ? distance : -distance)))
            start.press(forDuration: 0.05, thenDragTo: end)
        }
        XCTFail("Unreachable button: \(label)\n\(app.debugDescription)", file: file, line: line)
    }

    private func back() {
        let button = app.navigationBars.buttons.firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 5), app.debugDescription)
        button.tap()
    }

    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func tools() {
        app.swipeUp()
        XCTAssertTrue(app.staticTexts["Next period"].waitForExistence(timeout: 5))
        capture("Forecast")
        app.swipeUp()
        XCTAssertTrue(app.buttons["Past periods"].waitForExistence(timeout: 5))
    }

    func testPeriodDatesSymptomsAndHistoryNavigation() {
        periodJourney()
    }

    private func periodJourney(largeText: Bool = false) {
        launch(largeText: largeText)
        XCTAssertTrue(app.buttons["Start period"].waitForExistence(timeout: 15))
        // A launch-only assertion missed the physical Watch's ten-second watchdog.
        Thread.sleep(forTimeInterval: 12)
        XCTAssertEqual(app.state, .runningForeground)
        capture("Today empty")
        tap("Start period")
        capture("Start period editor")
        app.buttons.containing(.staticText, identifier: "First day").firstMatch.tap()
        capture("Date chooser")
        let year = Calendar.current.component(.year, from: Date())
        tap("Year \(year)")
        capture("Year chooser")
        tap(String(year))
        tap("Use date")
        tap("Start period")
        XCTAssertTrue(app.buttons["Symptoms"].waitForExistence(timeout: 5))
        capture("Today active")
        tap("Symptoms")
        capture("Symptoms")
        tap("Cramps")
        tap("Save symptoms")
        tap("Symptoms")
        XCTAssertEqual(app.buttons["Cramps"].value as? String, "Selected")
        tap("Change date")
        tap("Use date")
        back()
        tap("End period")
        capture("End period editor")
        tap("Save end date")
        tools()
        tap("Past periods")
        capture("History")
        app.buttons.containing(.staticText, identifier: "Period").firstMatch.tap()
        capture("Period detail")
        tap("Edit dates")
        capture("Edit dates")
        back()
        tap("Log symptoms")
        back()
        tap("Delete period")
        capture("Delete confirmation")
        tap("Delete period")
        XCTAssertTrue(app.staticTexts["Your periods will appear here."].waitForExistence(timeout: 5))
        tap("Add past period")
        capture("Past period editor")
        back()
        back()
        XCTAssertTrue(app.buttons["Past periods"].exists)
    }

    func testForecastSettingsPrivacyAndReminderNavigation() {
        settingsJourney()
    }

    private func settingsJourney(largeText: Bool = false) {
        launch("completed", largeText: largeText)
        XCTAssertTrue(app.buttons["Start period"].waitForExistence(timeout: 15))
        tools()
        tap("Settings")
        capture("Settings")
        tap("Privacy policy")
        capture("Privacy policy")
        XCUIDevice.shared.rotateDigitalCrown(delta: 2)
        XCTAssertEqual(app.state, .runningForeground)
        back()
        XCUIDevice.shared.rotateDigitalCrown(delta: -5)
        tap("Reminders")
        capture("Reminders")
        XCTAssertTrue(app.switches["Remind me"].waitForExistence(timeout: 5))
        app.switches["Remind me"].tap()
        XCUIDevice.shared.rotateDigitalCrown(delta: 1)
        XCTAssertEqual(app.state, .runningForeground)
        back()
        back()
        tap("Reminders")
        back()
        XCTAssertTrue(app.buttons["Settings"].exists)
    }

    func testLargeTextNavigation() {
        periodJourney(largeText: true)
        settingsJourney(largeText: true)
    }

    func testColdLaunchAndResume() {
        launch("active")
        XCTAssertTrue(app.buttons["Symptoms"].waitForExistence(timeout: 15))
        Thread.sleep(forTimeInterval: 12)
        XCTAssertEqual(app.state, .runningForeground)
        app.terminate()
        app.launch()
        XCTAssertTrue(app.buttons["Symptoms"].waitForExistence(timeout: 15))
        XCUIDevice.shared.press(.home)
        app.activate()
        XCTAssertTrue(app.buttons["Symptoms"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.state, .runningForeground)
    }
}
