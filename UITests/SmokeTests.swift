import XCTest

/// The app starts, every tab opens, and a game starts from Home, is played and comes back.
/// The one test that goes through the app the way a player does; everything else is layout,
/// gestures, or logic tested without the UI.
@MainActor final class SmokeTests: XCTestCase {
    func testTheAppStartsAndAGamePlays() {
        continueAfterFailure = false
        let app = XCUIApplication.forTesting()
        app.launchArguments = ["-resetGames"]
        app.launch()
        XCTAssertTrue(app.tab("Play").waitForExistence(timeout: 10))
        for (tab, title) in [("Techniques", "Techniques"), ("Statistics", "Statistics"), ("Settings", "Settings")] {
            app.tab(tab).tap()
            XCTAssertTrue(app.navigationBars[title].waitForExistence(timeout: 5), "\(tab) opens")
        }
        app.tab("Play").tap()

        // Free Play → Impossible starts at once, from the bundled bank.
        XCTAssertTrue(app.staticTexts["Open Play"].waitForExistence(timeout: 5))
        app.staticTexts["Open Play"].tap()
        let impossible = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Impossible")).firstMatch
        app.scroll(to: impossible).tap()
        let empty = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH 'Row ' AND label ENDSWITH ', empty'")).firstMatch
        XCTAssertTrue(empty.waitForExistence(timeout: 10), "the game opens on the board")
        XCTAssertFalse(app.tab("Play").exists && app.tab("Play").isHittable, "tabs are hidden during a game")

        // A note goes in, and the game is still there after going back Home.
        let position = empty.label.components(separatedBy: ", ").prefix(2).joined(separator: ", ")
        empty.tap()
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH '1,'")).firstMatch.tap()
        let cell = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", position + ",")).firstMatch
        XCTAssertNotEqual(cell.label, position + ", empty", "the move went in")
        for _ in 0..<3 where !app.buttons["continue"].exists { app.navigationBars.buttons.firstMatch.tap() }
        XCTAssertTrue(app.buttons["continue"].waitForExistence(timeout: 5), "Home offers to continue it")
        XCTAssertTrue(app.buttons["continue"].label.contains("Impossible"), app.buttons["continue"].label)
    }
}
