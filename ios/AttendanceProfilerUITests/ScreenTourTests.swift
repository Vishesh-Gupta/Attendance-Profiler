import XCTest

/// Walks the app as each role against the Firebase emulators filled by `npm run seed` (see
/// ../firebase), and saves a screenshot of every screen. It checks that screens can be reached;
/// the screenshots are for checking by eye that the layout holds up with realistic data.
///
/// Run it with the emulators up:
///     cd firebase && npx firebase emulators:exec --only auth,firestore --project demo-attendance \
///       'node seed.mjs && cd ../ios && xcodebuild test -project AttendanceProfiler.xcodeproj \
///        -scheme AttendanceProfiler -destination "platform=iOS Simulator,name=iPhone 16"'
final class ScreenTourTests: XCTestCase {
    private let app = XCUIApplication()
    private let password = "password123"
    private let currentEvent = "Hack the North 2026"
    private var shots = 0
    private var problems: [String] = []

    /// Screenshots land here on the Mac; the Simulator shares its file system.
    private var folder: URL {
        URL(fileURLWithPath: ProcessInfo.processInfo.environment["SCREENSHOT_DIR"] ?? "/tmp/attendance-ios-screenshots")
    }

    override func setUp() {
        continueAfterFailure = true
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    func testEveryRole() {
        launch()
        part("organizer") {
            try signIn("organizer")
            snap("org-home")
            scrollDown(); snap("org-home-2")
            try openTab("Events"); snap("org-events")
            scrollDown(); snap("org-events-2")
            scrollToTop()
            try tap(app.buttons["Calendar"]); snap("org-calendar")
            try tap(app.buttons["List"])
            scrollToTop()
            try openEvent(currentEvent); snap("org-event")
            scrollDown(); snap("org-event-2")
            scrollDown(); snap("org-event-3")
            scrollDown(); snap("org-event-4")
        }
        part("organizer applications") {
            try openTab("Events"); popToRoot(); scrollToTop()
            try openEvent(currentEvent)
            try tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Review'")).firstMatch, scrolling: true)
            snap("org-applications")
            scrollDown(); snap("org-applications-2")
        }
        part("organizer people") {
            try openTab("People"); snap("org-people")
            try tap(app.staticTexts["Ada Lovelace"].firstMatch); snap("org-person")
            scrollDown(); snap("org-person-2")
        }
        part("organizer projects") {
            try openTab("Projects"); snap("org-projects")
            try tap(app.staticTexts[currentEvent].firstMatch); snap("org-judging")
            scrollDown(); snap("org-judging-2")
        }
        part("sign out organizer") { try signOut() }

        part("participant") {
            try signIn("ada")
            snap("ada-home")
            scrollDown(); snap("ada-home-2")
            scrollToTop()
            try tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Show my check-in pass'")).firstMatch)
            snap("ada-pass")
            try tap(app.buttons["Done"])
            try openTab("Events"); snap("ada-events")
            try openEvent(currentEvent); snap("ada-event")
            scrollDown(); snap("ada-event-2")
            try openTab("My projects"); snap("ada-projects")
            try tap(app.staticTexts["Pocket Robot"].firstMatch); snap("ada-team")
            scrollDown(); snap("ada-team-2")
        }
        part("sign out participant") { try signOut() }

        part("judge") {
            try signIn("judge")
            snap("judge-home")
            try openTab("Judging"); snap("judge-list")
            try tap(app.staticTexts["Pocket Robot"].firstMatch, scrolling: true); snap("judge-project")
            scrollDown(); snap("judge-project-2")
        }
        part("sign out judge") { try signOut() }

        part("volunteer") {
            try signIn("volunteer")
            snap("vol-home")
            try openTab("Events")
            try openEvent(currentEvent); snap("vol-event")
            scrollDown(); snap("vol-event-2")
        }
        part("sign out volunteer") { try signOut() }

        part("dark mode") {
            // Starts the app again with the Dark setting chosen, as the Home screen's settings would.
            app.terminate()
            app.launchArguments += ["-appearance.mode", "dark"]
            launch()
            try signIn("longname")
            snap("dark-home")
            scrollDown(); snap("dark-home-2")
            try openTab("Events"); snap("dark-events")
            try openEvent(currentEvent); snap("dark-event")
            scrollDown(); snap("dark-event-2")
            try openTab("My projects"); snap("dark-projects")
        }

        XCTAssertTrue(problems.isEmpty, "Some screens could not be reached:\n" + problems.joined(separator: "\n"))
    }

    // MARK: Steps

    private func launch() {
        app.launchEnvironment["FIREBASE_EMULATOR_HOST"] = ProcessInfo.processInfo.environment["FIREBASE_EMULATOR_HOST"] ?? "127.0.0.1"
        app.launchEnvironment["UI_TESTING"] = "1"
        app.launch()
    }

    /// Runs one stretch of the tour. A step that can't find what it needs ends that stretch, records
    /// why with a screenshot, and lets the rest carry on.
    private func part(_ name: String, _ steps: () throws -> Void) {
        do {
            try XCTContext.runActivity(named: name) { _ in try steps() }
        } catch {
            // What the screen was showing helps explain why the step couldn't go on.
            let onScreen = app.staticTexts.allElementsBoundByIndex.prefix(12).map(\.label).joined(separator: " | ")
            problems.append("\(name): \(error) [on screen: \(onScreen)]")
            snap("problem-" + name.replacingOccurrences(of: " ", with: "-"))
            recover()
        }
    }

    private struct Missing: Error, CustomStringConvertible {
        let description: String
    }

    private func signIn(_ account: String) throws {
        let email = app.textFields["Email"]
        guard email.waitForExistence(timeout: 30) else { throw Missing(description: "no sign-in screen") }
        email.tap()
        email.typeText("\(account)@demo.test")
        let secure = app.textFields["Password"]
        secure.tap()
        secure.typeText(password)
        // Tapping the heading puts the keyboard away so the button is on screen.
        app.staticTexts["Attendance Profiler"].tap()
        try tap(app.buttons["auth.submit"])
        guard app.tabBars.buttons["Home"].waitForExistence(timeout: 30) else { throw Missing(description: "didn't reach Home after signing in as \(account)") }
        // Home shows a spinner until its data arrives.
        _ = app.staticTexts["Your attendance"].waitForExistence(timeout: 20)
        settle()
    }

    private func signOut() throws {
        try openTab("Home")
        popToRoot()
        scrollToTop()
        try tap(app.buttons["Sign out"])
        guard app.textFields["Email"].waitForExistence(timeout: 20) else { throw Missing(description: "didn't sign out") }
    }

    private func openTab(_ name: String) throws {
        // A glass tab bar shrinks to the current tab after scrolling down; tapping it opens it again.
        let button = app.tabBars.buttons[name]
        if !(button.exists && button.isHittable) {
            scrollToTop()
            let current = app.tabBars.buttons.firstMatch
            if !(button.exists && button.isHittable), current.exists { current.tap(); settle() }
        }
        try tap(button)
        settle()
    }

    private func openEvent(_ name: String) throws {
        try tap(app.staticTexts[name].firstMatch, scrolling: true)
        settle()
    }

    /// Taps `element`, optionally scrolling down a few screens to find it.
    private func tap(_ element: XCUIElement, scrolling: Bool = false) throws {
        var tries = scrolling ? 6 : 0
        while !(element.waitForExistence(timeout: tries > 0 ? 3 : 15) && element.isHittable) {
            guard tries > 0 else { throw Missing(description: "couldn't find \(element)") }
            tries -= 1
            scrollDown()
        }
        element.tap()
        settle()
    }

    private func popToRoot() {
        let bar = app.navigationBars.firstMatch
        for _ in 0..<4 {
            let back = bar.buttons.element(boundBy: 0)
            guard bar.exists, back.exists, back.isHittable, app.tabBars.firstMatch.exists else { return }
            // A root screen's bar has no back button; pushed screens do, as their first button.
            if app.navigationBars.count == 0 { return }
            if !isBackButton(back) { return }
            back.tap()
            settle()
        }
    }

    private func isBackButton(_ button: XCUIElement) -> Bool {
        let label = button.label
        return label == "Back" || ["Home", "Events", "People", "Projects", "My projects", "Judging"].contains(label) || button.identifier == "BackButton"
    }

    /// Gets back to something the next stretch can start from.
    private func recover() {
        if app.buttons["Cancel"].exists { app.buttons["Cancel"].tap() }
        if app.buttons["Done"].exists { app.buttons["Done"].tap() }
        if app.alerts.firstMatch.exists { app.alerts.firstMatch.buttons.firstMatch.tap() }
        popToRoot()
    }

    private func scrollDown() {
        let window = app.windows.firstMatch
        // Along the left edge, where no text box or slider takes the drag for itself.
        window.coordinate(withNormalizedOffset: CGVector(dx: 0.03, dy: 0.75))
            .press(forDuration: 0.05, thenDragTo: window.coordinate(withNormalizedOffset: CGVector(dx: 0.03, dy: 0.25)))
        settle()
    }

    private func scrollToTop() {
        let window = app.windows.firstMatch
        for _ in 0..<4 {
            window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3))
                .press(forDuration: 0.05, thenDragTo: window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.9)))
        }
        settle()
    }

    /// Gives data and animations a moment to arrive.
    private func settle() {
        Thread.sleep(forTimeInterval: 1.2)
    }

    private func snap(_ name: String) {
        shots += 1
        let data = XCUIScreen.main.screenshot().pngRepresentation
        let file = folder.appendingPathComponent(String(format: "%02d-%@.png", shots, name))
        try? data.write(to: file)
    }
}
