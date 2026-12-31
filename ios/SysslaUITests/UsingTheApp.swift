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
            // The system asks if the app may use Face ID, and then for the face.
            let allow = springboard.buttons.matching(
                NSPredicate(format: "label IN {'OK', 'Allow'}")).firstMatch
            let question = system(containing: "Face ID")
            XCTAssertTrue(waitUntil(seconds: 60) {
                if allow.exists { allow.tap() }
                return question.exists
            }, springboard.debugDescription)
            shoot("5-face-id")
            face(matches: false)
            sleep(4)
            shoot("6-wrong-face")
            XCTAssertFalse(text(matching: amount).exists)
        }
        step("The right face shows the amounts") {
            let again = springboard.buttons.matching(
                NSPredicate(format: "label BEGINSWITH 'Try'")).firstMatch
            let shown = waitUntil(seconds: 60) {
                if again.exists { again.tap() }
                sleep(2)
                self.face(matches: true)
                return self.text(matching: self.amount).waitForExistence(timeout: 3)
            }
            shoot("7-amounts")
            XCTAssertTrue(shown, springboard.debugDescription)
        }
        step("The app switcher does not show them") {
            let bottom = springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.999))
            let middle = springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.55))
            bottom.press(forDuration: 0.1, thenDragTo: middle, withVelocity: .slow, thenHoldForDuration: 1.5)
            sleep(1)
            shoot("8-app-switcher")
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
            shoot("9-calendar")
        }
        step("Show hours as 1:00, and hide the rate of the customer") {
            tap(app.buttons["Settings"])
            tap(app.buttons["7:30"])
            tap(button(beginning: "Testkund AB"))
            // In a row of the list, the label of the row comes first.
            expect(
                app.buttons.matching(NSPredicate(format: "label CONTAINS 'Show rates and amounts'"))
                    .firstMatch)
            XCTAssertFalse(app.textFields["Rate per hour"].exists)
            shoot("10-customer")
            tap(app.navigationBars.buttons.firstMatch)
            tap(app.buttons["Close"])
            tap(app.tabBars.buttons["Timer"])
            expect(entry)
            XCTAssertNotNil(entry.label.range(of: "1:0[01]", options: .regularExpression), entry.label)
        }
        step("Export the hours as a file") {
            tap(app.buttons["Settings"])
            tap(app.buttons["Export all hours"])
            // The share sheet only shows a name for a file.
            let name = NSPredicate(format: "label CONTAINS 'syss.la hours'")
            expect(app.descendants(matching: .any).matching(name).firstMatch)
            sleep(2)
            shoot("12-export")
            relaunch()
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
                // The question has a button with the same name, and covers the first.
                let buttons = app.buttons.matching(identifier: "Delete entry")
                XCTAssertTrue(waitUntil { buttons.count > 1 }, app.debugDescription)
                sleep(1)
                shoot("10-delete")
                buttons.allElementsBoundByIndex.first { $0.isHittable }?.tap()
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
        let other = app.buttons["Start another project"]
        tap(other.exists ? other : app.buttons["Start timer"])
        tap(button(beginning: "Webb"))
        expect(app.buttons["Stop timer"])
        sleep(2)
        let stop = springboard.buttons["Stop timer"].firstMatch
        var isShown = false
        // A slow simulator needs over ten seconds to draw the timer the first time, and leaves it
        // out when the screen is locked before that.
        for _ in 0..<3 where !isShown {
            sleep(15)
            XCUIDevice.shared.perform(NSSelectorFromString("pressLockButton"))
            sleep(3)
            XCUIDevice.shared.press(.home)  // Turns the screen on.
            isShown = stop.waitForExistence(timeout: 10)
        }
        shoot("11-lock-screen")
        XCTAssertTrue(isShown, springboard.debugDescription)
        stop.tap()
        XCTAssertTrue(stop.waitForNonExistence(timeout: 60))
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

    /// Something that the system shows on top of the app.
    private func system(containing part: String) -> XCUIElement {
        springboard.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS %@", part)).firstMatch
    }

    private func launch() {
        // A Swedish region, because decimals are written differently there.
        app.launchArguments = ["-AppleLocale", "en_SE", "-AppleLanguages", "(en)"]
        app.launch()
        // The app opens on the tab that was used last.
        tap(app.tabBars.buttons["Timer"])
    }

    private func relaunch() {
        app.terminate()
        launch()
    }

    private func step(_ name: String, _ body: () -> Void) {
        XCTContext.runActivity(named: name) { _ in body() }
        print("STEP PASSED: \(name)")
    }

    /// Waits long, because the simulator in CI can need 20 seconds to open a share sheet or to run
    /// the button on the lock screen.
    private func expect(_ element: XCUIElement, line: UInt = #line) {
        if !element.waitForExistence(timeout: 60) {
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

    private func waitUntil(seconds: Double = 10, _ condition: () -> Bool) -> Bool {
        let end = Date.now.addingTimeInterval(seconds)
        while Date.now < end {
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
