import XCTest

/// Uses the app the way a person does, with its real database and Face ID.
///
/// The simulator needs an enrolled face, see .github/workflows/ios.yml. The tests run in order of
/// their names, on an app that was never opened before.
@MainActor
final class UsingTheApp: XCTestCase {
    private let app = XCUIApplication()
    private let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
    private let work = "Testkund AB, Webb"
    // The hour can become 61 minutes, when the first test ran the timer for over half a minute.
    private let hour = "1,0[02] h"
    private let amount = "(950|96[56])"

    // MARK: Tests

    func test1TimerFromFirstStartToEditedEntry() {
        continueAfterFailure = false
        launch()

        step("Add a customer with a rate and a project") {
            tap(app.buttons["Start timer"])
            tap(app.buttons["New customer"])
            type("Testkund AB", in: app.textFields["Name"])
            type("950", in: app.textFields["Rate per hour"])
            tap(app.buttons["Add project"])
            type("Webb", in: app.textFields["Project name"])
            shoot("1-new-customer")
            tap(app.buttons["Save"])
        }
        step("Start the timer for the new project") {
            tap(button(beginning: "Webb"))
            expect(app.buttons["Stop timer"])
            shoot("2-running")
        }
        step("The timer keeps running when the app is closed") {
            relaunch()
            expect(app.buttons["Stop timer"])
        }
        step("Stop the timer") {
            tap(app.buttons["Stop timer"])
            expect(entry)
            expect(button(beginning: "Start again"))
        }
        step("Make the entry an hour long and write a note") {
            tap(entry)
            for _ in 0..<12 { tap(app.buttons["End 5 minutes later"]) }
            type("Möte", in: app.descendants(matching: .any)["Note"].firstMatch)
            expect(text(matching: hour))
            shoot("3-edited-entry")
            tap(app.buttons["Save"])
        }
        step("The change is still there after a restart") {
            relaunch()
            expect(entry)
            XCTAssertTrue(entry.label.contains("Möte"), entry.label)
            XCTAssertNotNil(entry.label.range(of: hour, options: .regularExpression), entry.label)
            shoot("4-after-restart")
        }
    }

    func test2AmountsNeedTheRightFace() {
        continueAfterFailure = false
        launch()
        tap(app.tabBars.buttons["Billing"])
        expect(text(matching: hour + " billable"))
        XCTAssertFalse(text(matching: amount).exists)

        step("The wrong face shows nothing") {
            tap(app.buttons["Show rates and amounts"])
            let allow = springboard.alerts.buttons.matching(
                NSPredicate(format: "label IN {'OK', 'Allow'}")).firstMatch
            if allow.waitForExistence(timeout: 5) { allow.tap() }
            sleep(2)
            face(matches: false)
            sleep(2)
            shoot("5-wrong-face")
            XCTAssertFalse(text(matching: amount).exists)
        }
        step("The right face shows the amounts") {
            let again = springboard.buttons.matching(
                NSPredicate(format: "label BEGINSWITH 'Try'")).firstMatch
            if again.exists { again.tap() }
            for _ in 0..<4 where !text(matching: amount).exists {
                sleep(1)
                face(matches: true)
                sleep(2)
            }
            expect(text(matching: amount))
            shoot("6-amounts")
        }
        step("The app switcher does not show them") {
            let bottom = springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.999))
            let middle = springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.55))
            bottom.press(forDuration: 0.1, thenDragTo: middle, withVelocity: .slow, thenHoldForDuration: 1.5)
            sleep(1)
            shoot("7-app-switcher")
        }
        step("They are hidden when the app comes back") {
            XCUIDevice.shared.press(.home)
            sleep(2)
            app.activate()
            expect(app.buttons["Show rates and amounts"])
            XCTAssertFalse(text(matching: amount).exists)
        }
    }

    func test3CalendarSettingsAndDeleting() {
        continueAfterFailure = false
        launch()
        step("The entry is in the calendar") {
            tap(app.tabBars.buttons["Calendar"])
            expect(entry)
            shoot("8-calendar")
        }
        step("Show hours as 1:00, and hide the rate of the customer") {
            tap(app.buttons["Settings"])
            tap(app.buttons["7:30"])
            tap(button(beginning: "Testkund AB"))
            expect(app.buttons["Show rates and amounts"])
            XCTAssertFalse(app.textFields["Rate per hour"].exists)
            shoot("9-customer")
            tap(app.navigationBars.buttons.firstMatch)
            tap(app.buttons["Close"])
            tap(app.tabBars.buttons["Timer"])
            expect(entry)
            XCTAssertNotNil(entry.label.range(of: "1:0[01]", options: .regularExpression), entry.label)
        }
        step("Add time by hand") {
            tap(app.buttons["Add time by hand"])
            tap(app.buttons["Save"])
            XCTAssertTrue(waitUntil { self.entries.count == 2 }, "\(entries.count) entries")
        }
        step("Delete both entries") {
            for left in [1, 0] {
                tap(entry)
                app.swipeUp()
                tap(app.buttons["Delete entry"].firstMatch)
                let confirm = app.buttons.matching(identifier: "Delete entry")
                XCTAssertTrue(waitUntil { confirm.count > 1 || app.sheets.buttons["Delete entry"].exists })
                confirm.allElementsBoundByIndex.last?.tap()
                XCTAssertTrue(waitUntil { self.entries.count == left }, "\(entries.count) entries")
            }
            relaunch()
            expect(app.buttons["Start timer"])
            XCTAssertEqual(entries.count, 0)
        }
    }

    func test4StopFromTheLockScreen() {
        continueAfterFailure = false
        launch()
        tap(app.buttons["Start timer"])
        tap(button(beginning: "Webb"))
        expect(app.buttons["Stop timer"])
        sleep(2)
        XCUIDevice.shared.press(.home)
        sleep(2)
        // The notification center shows the same as the lock screen.
        let top = springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.001))
        top.press(
            forDuration: 0.1,
            thenDragTo: springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.8)))
        sleep(2)
        shoot("10-lock-screen")
        let stop = springboard.buttons["Stop timer"].firstMatch
        tap(stop)
        XCTAssertTrue(stop.waitForNonExistence(timeout: 10))
        app.activate()
        expect(entry)
        XCTAssertFalse(app.buttons["Stop timer"].exists)
    }

    // MARK: Helpers

    private var entries: XCUIElementQuery {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", work))
    }
    private var entry: XCUIElement { entries.firstMatch }

    private func button(beginning label: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", label)).firstMatch
    }

    private func text(matching pattern: String) -> XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label MATCHES %@", ".*\(pattern).*")).firstMatch
    }

    private func launch() {
        // A Swedish region, because decimals are written differently there.
        app.launchArguments = ["-AppleLocale", "en_SE", "-AppleLanguages", "(en)"]
        app.launch()
    }

    private func relaunch() {
        app.terminate()
        launch()
    }

    private func step(_ name: String, _ body: () -> Void) {
        XCTContext.runActivity(named: name) { _ in body() }
        print("STEP PASSED: \(name)")
    }

    private func expect(_ element: XCUIElement, line: UInt = #line) {
        if !element.waitForExistence(timeout: 10) {
            shoot("failure-line-\(line)")
            XCTFail("Missing: \(element)\n\(app.debugDescription)", line: line)
        }
    }

    private func tap(_ element: XCUIElement, line: UInt = #line) {
        expect(element, line: line)
        element.tap()
    }

    private func type(_ text: String, in field: XCUIElement, line: UInt = #line) {
        tap(field, line: line)
        field.typeText(text)
    }

    private func waitUntil(_ condition: () -> Bool) -> Bool {
        for _ in 0..<20 {
            if condition() { return true }
            usleep(500_000)
        }
        return condition()
    }

    /// Answers a question for Face ID or Touch ID, like the Features menu of the simulator.
    private func face(matches: Bool) {
        for sensor in ["pearl", "fingerTouch"] {
            let name = "com.apple.BiometricKit_Sim.\(sensor).\(matches ? "match" : "nomatch")"
            CFNotificationCenterPostNotification(
                CFNotificationCenterGetDarwinNotifyCenter(), CFNotificationName(name as CFString), nil,
                nil, true)
        }
    }

    /// Saves a picture of the whole screen where CI picks it up.
    private func shoot(_ name: String) {
        let screenshot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        if let folder = ProcessInfo.processInfo.environment["SCREENSHOTS"] {
            try? screenshot.pngRepresentation.write(to: URL(filePath: folder).appending(path: "test-\(name).png"))
        }
    }
}
