import XCTest

/// Fill, in the game menu: Fill Notes toggles (fill, then take Fill's notes back out); Fill All
/// Notes and Clear All Notes sit beside it.
/// Positions are in `BoardInputTests.puzzle`: r2c3 is 2 4 7 after Fill.
final class FillOptionsTests: XCTestCase {
    var app: XCUIApplication!

    override func setUp() { continueAfterFailure = false }

    func launch(_ layout: String) {
        app = XCUIApplication.forTesting()
        app.launchArguments = ["-padLayout", layout, "-puzzle", BoardInputTests.puzzle,
                               "-noteNotation", "manual", "-smartEntry", "NO"]
        app.launch()
        XCTAssertTrue(cell(2, 3).waitForExistence(timeout: 10))
    }

    func cell(_ r: Int, _ c: Int) -> XCUIElement {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH %@", "Row \(r), column \(c),"))
            .firstMatch
    }

    var filled: String { "Row 2, column 3, notes 2 4 7" }
    var empty: String { "Row 2, column 3, empty" }

    func testFillTogglesFromTheMenu() {
        launch("onePad")
        app.gameMenu("Fill Notes")
        XCTAssertEqual(cell(2, 3).label, filled)
        app.gameMenu("Unfill Notes")
        XCTAssertEqual(cell(2, 3).label, empty)
    }

    func testFillAllWhileUnfillIsOffered() {
        launch("onePad")
        app.gameMenu("Fill Notes")
        cell(2, 3).tap()
        app.buttons["Notes"].tap()
        app.buttons["Note 4"].tap()   // removes the 4
        XCTAssertEqual(cell(2, 3).label, "Row 2, column 3, notes 2 7")
        app.gameMenu("Fill All Notes")
        XCTAssertEqual(cell(2, 3).label, filled)
    }

    func testClearAllRemovesEveryNoteTwoPads() {
        launch("twoPads")
        app.gameMenu("Fill Notes")
        XCTAssertEqual(cell(2, 3).label, filled)
        app.gameMenu("Clear All Notes")
        XCTAssertEqual(cell(2, 3).label, empty)
        XCTAssertEqual(cell(9, 1).label, "Row 9, column 1, empty")
        app.buttons["Undo"].tap()
        XCTAssertEqual(cell(2, 3).label, filled, "one undo step brings them back")
    }
}
