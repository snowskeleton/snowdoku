import XCTest

extension XCUIApplication {
    /// The app as every UI test launches it: with animations off and no first-launch introduction, so taps don't wait for
    /// transitions to settle. The flag rides in the environment, so tests can still assign
    /// `launchArguments` wholesale.
    static func forTesting() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["SNOWDOKU_NO_ANIMATIONS"] = "1"
        // The first-launch Smart Entry introduction would cover every test's first screen.
        app.launchEnvironment["SNOWDOKU_SKIP_INTRO"] = "1"
        // Smart Entry's pad has no mode keys and Auto notes no Center key; tests of other input start without
        // them and pass `-smartEntry YES` or `-noteNotation auto` to get them.
        app.launchEnvironment["SNOWDOKU_CLASSIC_PADS"] = "1"
        return app
    }

    /// Picks `item` from the game menu (•••), waiting for the menu to open.
    func gameMenu(_ item: String, file: StaticString = #filePath, line: UInt = #line) {
        buttons["Game menu"].firstMatch.tap()
        let b = buttons[item].firstMatch
        XCTAssertTrue(b.waitForExistence(timeout: 5), "the game menu offers \(item)", file: file, line: line)
        b.tap()
    }

    /// Fill (from the game menu): fills notes, or takes Fill's notes back out once they're in.
    func fill(file: StaticString = #filePath, line: UInt = #line) {
        buttons["Game menu"].firstMatch.tap()
        let fill = buttons["Fill Notes"].firstMatch, unfill = buttons["Unfill Notes"].firstMatch
        XCTAssertTrue(fill.waitForExistence(timeout: 5) || unfill.exists, "the game menu offers Fill", file: file, line: line)
        (fill.exists ? fill : unfill).tap()
    }
}
