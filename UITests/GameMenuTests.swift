import XCTest

/// The controls rework: Redo, the highlighter, the game menu's Shuffle and Settings, and the
/// controls locked under a hint. Positions are in `BoardInputTests.puzzle` (r1c3 is 4).
final class GameMenuTests: XCTestCase {
    var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication.forTesting()
        app.launchArguments = ["-puzzle", BoardInputTests.puzzle, "-padLayout", "twoPads", "-smartEntry", "NO", "-highlightColor", "1"]
        app.launch()
        XCTAssertTrue(cell(1, 3).waitForExistence(timeout: 10))
    }

    func cell(_ r: Int, _ c: Int) -> XCUIElement {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH %@", "Row \(r), column \(c),"))
            .firstMatch
    }

    func bigDigit(_ d: Int) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "\(d),")).firstMatch
    }

    func place4() {
        cell(1, 3).tap()
        bigDigit(4).tap()
        XCTAssertEqual(cell(1, 3).label, "Row 1, column 3, 4")
    }

    func testRedoBringsBackTheUndoneMove() {
        XCTAssertFalse(app.buttons["Redo"].isEnabled)
        place4()
        app.buttons["Undo"].tap()
        XCTAssertEqual(cell(1, 3).label, "Row 1, column 3, empty")
        app.buttons["Redo"].tap()
        XCTAssertEqual(cell(1, 3).label, "Row 1, column 3, 4")
    }

    func testHighlighterPaintsAndClearsCells() {
        app.buttons["Highlight"].tap()
        XCTAssertTrue(app.buttons["Done"].waitForExistence(timeout: 5), "the palette covers the pads")
        cell(1, 3).tap()
        XCTAssertEqual(cell(1, 3).label, "Row 1, column 3, empty, highlighted yellow")
        app.buttons["Blue"].tap()
        cell(1, 3).tap()
        XCTAssertEqual(cell(1, 3).label, "Row 1, column 3, empty, highlighted blue")
        cell(1, 3).tap()
        XCTAssertEqual(cell(1, 3).label, "Row 1, column 3, empty", "the same color again clears the cell")
        cell(2, 2).tap()
        app.buttons["Done"].tap()
        XCTAssertFalse(app.buttons["Done"].exists)
        XCTAssertEqual(cell(2, 2).label, "Row 2, column 2, empty, highlighted blue")
        place4()
    }

    func testShuffleRotatesTheGameAndItsHistory() {
        place4()
        app.gameMenu("Shuffle")
        let rotate = app.buttons["Rotate"].firstMatch
        XCTAssertTrue(rotate.waitForExistence(timeout: 5))
        rotate.tap()
        // A quarter turn clockwise: r1c3 goes to r3c9, the given 5 in r1c1 to r1c9.
        XCTAssertEqual(cell(3, 9).label, "Row 3, column 9, 4")
        XCTAssertEqual(cell(1, 9).label, "Row 1, column 9, 5, given")
        app.buttons["Undo"].tap()
        XCTAssertEqual(cell(3, 9).label, "Row 3, column 9, empty", "undo takes back the move where it is now")
    }

    func testControlsUnderAHintCloseItInstead() {
        place4()
        app.buttons["Hint"].firstMatch.tap()
        let text = app.staticTexts["hintText"]
        XCTAssertTrue(text.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Undo"].isEnabled, "controls are locked under a hint")
        app.buttons["Undo"].tap()
        XCTAssertTrue(text.waitForNonExistence(timeout: 5), "the tap closed the hint")
        XCTAssertEqual(cell(1, 3).label, "Row 1, column 3, 4", "and undid nothing")
        XCTAssertTrue(app.buttons["Undo"].isEnabled)
    }

    func testSwipingTheHintDownClosesIt() {
        app.buttons["Hint"].firstMatch.tap()
        let text = app.staticTexts["hintText"]
        XCTAssertTrue(text.waitForExistence(timeout: 5))
        text.swipeDown()
        XCTAssertTrue(text.waitForNonExistence(timeout: 5))
    }

    func testSettingsOpenOverTheGame() {
        app.gameMenu("Settings")
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
        app.buttons["Done"].tap()
        XCTAssertTrue(cell(1, 3).waitForExistence(timeout: 5))
        XCTAssertFalse(app.navigationBars["Settings"].exists)
    }
}
