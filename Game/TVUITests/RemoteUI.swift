import XCTest

/// The Back button, which XCTest calls Menu, pauses and resumes a run. On the
/// start and result screens the press belongs to the system and leaves the app.
final class RemoteUI: XCTestCase {
    @MainActor
    private func open() -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["NUTTY_AUDIT_MUTE"] = "1"
        app.launchEnvironment["NUTTY_SCALE"] = "0.33"
        // The old oak ends on its first branch, which the result test needs.
        app.launchEnvironment["NUTTY_KIND"] = "practice"
        app.launch()
        XCTAssertTrue(app.buttons["Start climb"].waitForExistence(timeout: 120),
                      "On screen: \((app.buttons.allElementsBoundByIndex + app.staticTexts.allElementsBoundByIndex).map(\.label)), state \(app.state.rawValue)")
        return app
    }

    /// The state only changes while the run loop turns, so do not just sleep.
    @MainActor
    private func leaves(_ app: XCUIApplication) -> Bool {
        let end = Date().addingTimeInterval(10)
        while app.state == .runningForeground && Date() < end {
            RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        }
        return app.state != .runningForeground
    }

    @MainActor
    func testMenuLeavesFromStart() {
        let app = open()
        XCUIRemote.shared.press(.menu)
        XCTAssertTrue(leaves(app))
    }

    /// With nobody steering, the first branch ends a run in under three seconds. A
    /// stalled simulator can miss that, and Menu then rightly leaves from the result
    /// screen. Start again if so. Do not query the screen between the two presses.
    @MainActor
    private func openPaused() -> XCUIApplication? {
        for _ in 0..<3 {
            let app = open()
            XCUIRemote.shared.press(.select)
            XCUIRemote.shared.press(.menu)
            if app.buttons["Resume"].waitForExistence(timeout: 5) { return app }
            app.terminate()
        }
        return nil
    }

    @MainActor
    func testMenuPausesResumesAndLeavesFromResult() throws {
        let app = try XCTUnwrap(openPaused(), "Menu never paused a run"), remote = XCUIRemote.shared
        remote.press(.menu)
        // A hosted simulator draws so few frames that three seconds of play can take half a minute.
        XCTAssertTrue(app.buttons["Climb again"].waitForExistence(timeout: 45),
                      "No result. On screen: \((app.buttons.allElementsBoundByIndex + app.staticTexts.allElementsBoundByIndex).map(\.label))")
        XCTAssertEqual(app.state, .runningForeground)
        remote.press(.menu)
        XCTAssertTrue(leaves(app))
    }
}
