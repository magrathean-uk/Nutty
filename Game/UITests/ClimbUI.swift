import XCTest

final class ClimbUI: XCTestCase {
    /// A hosted simulator has no real graphics chip and takes minutes to build the shaders. Here it is 7 s.
    private static let loading: TimeInterval = 240
    /// What stands on the screen, for a log that has no pictures.
    @MainActor
    private static func shown(_ app: XCUIApplication) -> String {
        "On screen: \((app.buttons.allElementsBoundByIndex+app.staticTexts.allElementsBoundByIndex).map(\.label)), state \(app.state.rawValue)"
    }

    @MainActor
    func testColdStartPauseHitRetry() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["NUTTY_AUDIT_MUTE"] = "1"
        app.launchEnvironment["NUTTY_SCALE"] = "0.5"
        // The old oak is the fixed course that ends on its first branch.
        app.launchEnvironment["NUTTY_KIND"] = "practice"
        app.launch()
        let start = app.buttons["Start climb"]
        XCTAssertTrue(start.waitForExistence(timeout: Self.loading),Self.shown(app))
        // Start and Options are all there is.
        let options = app.buttons["Options"]
        XCTAssertTrue(options.waitForExistence(timeout: 10))
        // The system draws a menu's button as one inside another, in the same place.
        XCTAssertEqual(app.buttons.count-options.buttons.count,2,app.debugDescription)
        let ready = XCTAttachment(screenshot:app.screenshot())
        ready.name = "Ready"
        ready.lifetime = .keepAlways
        add(ready)
        let pause = app.buttons["Pause"]
        start.tap()
        // XCUI resolves the button during tap. Waiting for its next one-second
        // poll wastes much of the approach to the first branch.
        pause.tap()
        let resume = app.buttons["Resume"]
        XCTAssertTrue(resume.waitForExistence(timeout:3))
        XCTAssertFalse(pause.exists)
        sleep(1)
        XCTAssertTrue(resume.exists)
        resume.tap()
        // On a slow simulator there can be less than one polling interval
        // between resuming and hitting the branch. Verify that play advances
        // from the held state to impact, then capture a fresh climb on retry.
        XCTAssertFalse(resume.exists)
        let retry = app.buttons["Climb again"]
        XCTAssertTrue(retry.waitForExistence(timeout:9))
        XCTAssertTrue(app.staticTexts["Lost grip"].exists)
        XCTAssertFalse(pause.exists)
        let result = XCTAttachment(screenshot:app.screenshot())
        result.name = "Branch impact"
        result.lifetime = .keepAlways
        add(result)
        retry.tap()
        XCTAssertTrue(pause.exists || pause.waitForExistence(timeout: 2))
        XCTAssertFalse(retry.exists)
        XCTAssertFalse(app.staticTexts["Lost grip"].exists)
        let climb = XCTAttachment(screenshot:app.screenshot())
        climb.name = "Climbing"
        climb.lifetime = .keepAlways
        add(climb)
        app.terminate()
    }

    @MainActor
    func testEndlessRunPausesAndResumes() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["NUTTY_AUDIT_MUTE"] = "1"
        app.launchEnvironment["NUTTY_SCALE"] = "0.5"
        app.launchEnvironment["NUTTY_KIND"] = "endless"
        app.launch()
        let start = app.buttons["Start climb"]
        XCTAssertTrue(start.waitForExistence(timeout: Self.loading),Self.shown(app))
        start.tap()
        let pause = app.buttons["Pause"]
        let hearts = app.descendants(matching: .any)["Hearts"]
        let height = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Height '")).firstMatch
        XCTAssertTrue(hearts.waitForExistence(timeout: 3))
        XCTAssertTrue(height.exists)
        let climb = XCTAttachment(screenshot: app.screenshot())
        climb.name = "Endless climb"
        climb.lifetime = .keepAlways
        add(climb)
        pause.tap()
        let resume = app.buttons["Resume"]
        XCTAssertTrue(resume.waitForExistence(timeout: 3))
        XCTAssertFalse(pause.exists)
        resume.tap()
        XCTAssertTrue(pause.waitForExistence(timeout: 3))
        XCTAssertTrue(hearts.exists)
        // The other view, and back, so that the choice does not outlive the test.
        app.buttons["From behind"].tap()
        let back = app.buttons["Through its eyes"]
        XCTAssertTrue(back.waitForExistence(timeout: 3))
        let chase = XCTAttachment(screenshot: app.screenshot())
        chase.name = "From behind"
        chase.lifetime = .keepAlways
        add(chase)
        back.tap()
        XCTAssertTrue(app.buttons["From behind"].waitForExistence(timeout: 3))
        app.terminate()
    }

    /// The panel grows with the player's text size. The start button must stay on the screen.
    @MainActor
    func testStartFitsAtTheLargestText() {
        let app = XCUIApplication()
        app.launchEnvironment["NUTTY_AUDIT_MUTE"] = "1"
        app.launchEnvironment["NUTTY_SCALE"] = "0.5"
        app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch()
        let start = app.buttons["Start climb"]
        XCTAssertTrue(start.waitForExistence(timeout: Self.loading),Self.shown(app))
        XCTAssertTrue(app.frame.contains(start.frame))
        let ready = XCTAttachment(screenshot: app.screenshot())
        ready.name = "Large text"
        ready.lifetime = .keepAlways
        add(ready)
        app.terminate()
    }
}
