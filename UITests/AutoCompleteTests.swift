import XCTest

/// The Finish button: offered only above Beginner, with no mistakes, when few cells remain.
final class AutoCompleteTests: XCTestCase {
    static let hard = "...165...6.....7......93.........3.98.19...7...5..7.1.........61.8.3...4..95.4.3."
    static let beginner = "530070000600195000098000060800060003400803001700020006060000280000419005000080079"

    override func setUp() { continueAfterFailure = false }

    func launch(_ puzzle: String, leaving: Int, wrong: Bool = false) -> XCUIApplication {
        let app = XCUIApplication.forTesting()
        app.launchArguments = ["-padLayout", "twoPads", "-puzzle", puzzle, "-prefill", "\(leaving)"] + (wrong ? ["-wrong"] : [])
        app.launch()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH '1,'")).firstMatch.waitForExistence(timeout: 10))
        return app
    }

    func testFinishSolvesThePuzzle() {
        let app = launch(Self.hard, leaving: 10)
        let finish = app.buttons["Finish puzzle"]
        XCTAssertTrue(finish.waitForExistence(timeout: 5))
        finish.tap()
        // 10 cells at half a second each.
        XCTAssertTrue(app.staticTexts["Solved!"].waitForExistence(timeout: 15))
    }

    /// The completion card offers an optional star rating; tapping a star records it.
    func testRatingTheSolvedPuzzle() {
        let app = launch(Self.hard, leaving: 1)
        app.buttons["Finish puzzle"].tap()
        XCTAssertTrue(app.staticTexts["Rate this puzzle"].waitForExistence(timeout: 10))
        app.buttons["4 stars"].tap()
        XCTAssertTrue(app.staticTexts["Thanks!"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["4 stars"].isSelected)
        XCTAssertFalse(app.buttons["5 stars"].isSelected)
        XCTAssertTrue(app.buttons["Next puzzle"].exists, "rating is optional and leaves the card's buttons")
    }

    func testNotOfferedWithAMistake() {
        let app = launch(Self.hard, leaving: 10, wrong: true)
        XCTAssertFalse(app.buttons["Finish puzzle"].waitForExistence(timeout: 3))
    }

    func testNotOfferedWithManyCellsLeft() {
        let app = launch(Self.hard, leaving: 30)
        XCTAssertFalse(app.buttons["Finish puzzle"].waitForExistence(timeout: 3))
    }

    func testNotOfferedOnBeginner() {
        let app = launch(Self.beginner, leaving: 10)
        XCTAssertFalse(app.buttons["Finish puzzle"].waitForExistence(timeout: 3))
    }
}
