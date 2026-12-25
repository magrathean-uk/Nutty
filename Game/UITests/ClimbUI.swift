import XCTest

final class ClimbUI: XCTestCase {
    /// A hosted simulator has no real graphics chip and takes minutes to build the shaders. Here it is 7 s.
    private static let loading: TimeInterval = 240
    /// What stands on the screen, for a log that has no pictures.
    @MainActor
    private static func shown(_ app: XCUIApplication) -> String {
        "On screen: \((app.buttons.allElementsBoundByIndex+app.staticTexts.allElementsBoundByIndex).map(\.label)), state \(app.state.rawValue)"
    }

    /// The words on everything that one look at the screen shows. Two questions one after the other may meet two
    /// different moments of a run, and on a slow simulator there is a whole climb between them. All that has to be
    /// true together is asked of one look.
    @MainActor
    private static func look(_ app: XCUIApplication) throws -> Set<String> {
        var words = Set<String>(), left: [XCUIElementSnapshot] = [try app.snapshot()]
        while let one = left.popLast() {
            if !one.label.isEmpty {words.insert(one.label)}
            left += one.children
        }
        return words
    }
    /// Looks until one look has all of `there` and none of `gone`, and gives back the last one either way.
    @MainActor
    private static func look(_ app: XCUIApplication, for there: Set<String>, without gone: Set<String>, within seconds: TimeInterval) throws -> Set<String> {
        let end = Date().addingTimeInterval(seconds)
        var words = try look(app)
        while !(there.isSubset(of:words) && gone.isDisjoint(with:words)) && Date() < end {words = try look(app)}
        return words
    }
    @MainActor
    private static func expect(_ app: XCUIApplication, _ there: Set<String>, without gone: Set<String>, within seconds: TimeInterval, line: UInt = #line) throws {
        let words = try look(app,for:there,without:gone,within:seconds)
        XCTAssertTrue(there.isSubset(of:words) && gone.isDisjoint(with:words),"On screen: \(words.sorted())",line:line)
    }

    @MainActor
    func testColdStartPauseHitRetry() throws {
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
        try Self.expect(app,["Resume"],without:["Pause"],within:0)
        sleep(1)
        try Self.expect(app,["Resume"],without:["Pause"],within:0)
        resume.tap()
        // On a slow simulator there can be less than one polling interval
        // between resuming and hitting the branch. Verify that play advances
        // from the held state to impact, then capture a fresh climb on retry.
        XCTAssertFalse(resume.exists)
        let retry = app.buttons["Climb again"]
        XCTAssertTrue(retry.waitForExistence(timeout:9))
        try Self.expect(app,["Climb again","Lost grip"],without:["Pause"],within:0)
        let result = XCTAttachment(screenshot:app.screenshot())
        result.name = "Branch impact"
        result.lifetime = .keepAlways
        add(result)
        retry.tap()
        // Nobody steers, so the next branch ends this climb as well, and soon.
        try Self.expect(app,["Pause"],without:["Climb again","Lost grip"],within:2)
        let climb = XCTAttachment(screenshot:app.screenshot())
        climb.name = "Climbing"
        climb.lifetime = .keepAlways
        add(climb)
        app.terminate()
    }

    @MainActor
    func testEndlessRunPausesAndResumes() throws {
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
        XCTAssertTrue(hearts.waitForExistence(timeout: 3))
        let running = try Self.look(app)
        XCTAssertTrue(running.isSuperset(of: ["Pause","Hearts"]) && running.contains {$0.hasPrefix("Height ")} && !running.contains("Start climb"),
                      "On screen: \(running.sorted())")
        let climb = XCTAttachment(screenshot: app.screenshot())
        climb.name = "Endless climb"
        climb.lifetime = .keepAlways
        add(climb)
        pause.tap()
        let resume = app.buttons["Resume"]
        XCTAssertTrue(resume.waitForExistence(timeout: 3))
        try Self.expect(app,["Resume"],without:["Pause"],within:0)
        resume.tap()
        XCTAssertTrue(pause.waitForExistence(timeout: 3))
        try Self.expect(app,["Pause","Hearts"],without:["Resume"],within:0)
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
