import XCTest

final class ClimbUI: XCTestCase {
    @MainActor
    func testColdStartPauseHitRetry() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["NUTTY_AUDIT_MUTE"] = "1"
        app.launch()
        let start = app.buttons["Start climb"]
        XCTAssertTrue(start.waitForExistence(timeout: 35))
        let ready = XCTAttachment(screenshot:app.screenshot())
        ready.name = "Ready"
        ready.lifetime = .keepAlways
        add(ready)
        let pause = app.buttons["Pause"]
        start.tap()
        // XCUI resolves the button during tap. Waiting for its next one-second
        // poll wastes much of the approach to the first branch.
        // The 44 pt button must also respond just outside the painted circle.
        pause.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.1)).tap()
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

    /// The panel grows with the player's text size. The start button must stay on the screen.
    @MainActor
    func testStartFitsAtTheLargestText() {
        let app = XCUIApplication()
        app.launchEnvironment["NUTTY_AUDIT_MUTE"] = "1"
        app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch()
        let start = app.buttons["Start climb"]
        XCTAssertTrue(start.waitForExistence(timeout: 35))
        XCTAssertTrue(app.frame.contains(start.frame))
        let ready = XCTAttachment(screenshot: app.screenshot())
        ready.name = "Large text"
        ready.lifetime = .keepAlways
        add(ready)
        app.terminate()
    }
}
