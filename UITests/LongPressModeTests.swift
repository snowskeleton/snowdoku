import XCTest

/// Long-pressing a cell switches between entering values and notes, without reaching for the pads.
final class LongPressModeTests: XCTestCase {
    var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
    }

    func launch(_ extra: [String] = []) {
        app = XCUIApplication()
        app.launchArguments = ["-puzzle", BoardInputTests.puzzle] + extra
        app.launch()
        XCTAssertTrue(bigDigit(4).waitForExistence(timeout: 10))
    }

    func cell(_ r: Int, _ c: Int) -> XCUIElement {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH %@", "Row \(r), column \(c),"))
            .firstMatch
    }

    func bigDigit(_ d: Int) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "\(d),")).firstMatch
    }

    func testTwoPadsLongPressMovesTheArmedDigitToTheOtherPad() {
        launch()
        bigDigit(4).tap()
        cell(1, 3).press(forDuration: 0.8)
        XCTAssertTrue(app.buttons["Note 4"].isSelected, "the armed 4 moved to the notes pad")
        XCTAssertFalse(bigDigit(4).isSelected)
        XCTAssertEqual(cell(1, 3).label, "Row 1, column 3, empty", "the long press itself enters nothing")
        cell(1, 3).tap()
        XCTAssertEqual(cell(1, 3).label, "Row 1, column 3, notes 4")

        cell(2, 3).press(forDuration: 0.8)
        XCTAssertTrue(bigDigit(4).isSelected, "and back to the big pad")
        cell(2, 3).tap()
        XCTAssertTrue(cell(2, 3).label.hasPrefix("Row 2, column 3, 4"), cell(2, 3).label)
    }

    func testTwoPadsLongPressWithNothingArmedLeavesTheCellAlone() {
        launch()
        cell(1, 3).press(forDuration: 0.8)
        XCTAssertFalse(cell(1, 3).isSelected, "a long press doesn't select")
        cell(1, 3).tap()
        XCTAssertTrue(cell(1, 3).isSelected, "and the next tap still works")
    }

    func testOnePadLongPressSwitchesDigitsAndNotes() {
        launch(["-padLayout", "onePad"])
        XCTAssertTrue(app.buttons["Digits"].isSelected)
        cell(1, 3).press(forDuration: 0.8)
        XCTAssertTrue(app.buttons["Notes"].isSelected)
        cell(1, 3).tap()
        app.buttons["Note 6"].tap()
        XCTAssertEqual(cell(1, 3).label, "Row 1, column 3, notes 6")

        // Back to Digits, then to Center (the last note mode used) rather than Notes.
        cell(1, 4).press(forDuration: 0.8)
        XCTAssertTrue(app.buttons["Digits"].isSelected)
        app.buttons["Center"].tap()
        app.buttons["Digits"].tap()
        cell(1, 4).press(forDuration: 0.8)
        XCTAssertTrue(app.buttons["Center"].isSelected, "returns to the last note mode")
    }
}
