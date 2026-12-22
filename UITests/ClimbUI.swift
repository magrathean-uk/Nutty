import XCTest

final class ClimbUI: XCTestCase {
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
        start.tap()
        let pause = app.buttons["Pause"]
        XCTAssertTrue(pause.waitForExistence(timeout:3))
        pause.tap()
        let resume = app.buttons["Resume"]
        XCTAssertTrue(resume.waitForExistence(timeout:3))
        sleep(1)
        XCTAssertTrue(resume.exists)
        resume.tap()
        XCTAssertTrue(pause.waitForExistence(timeout:3))
        let climb = XCTAttachment(screenshot:app.screenshot())
        climb.name = "Climbing"
        climb.lifetime = .keepAlways
        add(climb)
        let retry = app.buttons["Climb again"]
        XCTAssertTrue(retry.waitForExistence(timeout:9))
        XCTAssertTrue(app.staticTexts["Lost grip"].exists)
        let result = XCTAttachment(screenshot:app.screenshot())
        result.name = "Branch impact"
        result.lifetime = .keepAlways
        add(result)
        retry.tap()
        XCTAssertTrue(pause.waitForExistence(timeout:3))
        XCTAssertFalse(retry.exists)
        app.terminate()
    }
}
