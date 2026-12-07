import XCTest

/// Long-pressing a cell switches between entering values and notes, without reaching for the pads.
final class LongPressModeTests: XCTestCase {
    var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
    }

    func launch(_ extra: [String] = []) {
        app = XCUIApplication.forTesting()
        app.launchArguments = ["-puzzle", BoardInputTests.puzzle] + (extra.contains("-padLayout") ? [] : ["-padLayout", "twoPads"]) + (extra.contains("-noteNotation") ? [] : ["-noteNotation", "manual"]) + extra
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
        XCTAssertEqual(cell(1, 3).label, "Row 1, column 3, notes 4", "letting go enters it as a note")
        cell(1, 4).tap()
        XCTAssertEqual(cell(1, 4).label, "Row 1, column 4, notes 4", "taps keep entering notes")

        cell(2, 3).press(forDuration: 0.8)
        XCTAssertTrue(bigDigit(4).isSelected, "and back to the big pad")
        XCTAssertTrue(cell(2, 3).label.hasPrefix("Row 2, column 3, 4"), "entering a value: \(cell(2, 3).label)")
    }

    func testTwoPadsLongPressWithNothingArmedSelectsLikeATap() {
        launch()
        cell(1, 3).press(forDuration: 0.8)
        XCTAssertTrue(cell(1, 3).isSelected, "letting go selects the cell")
        cell(1, 3).tap()
        XCTAssertFalse(cell(1, 3).isSelected, "and the next tap deselects it, as usual")
    }

    func testOnePadLongPressSwitchesDigitsAndNotes() {
        // The 6 placed in r2c3 is wrong; Delay mistakes would hold it and stop the next move (the r1c4 note) to show it.
        launch(["-padLayout", "onePad", "-delayMistakes", "NO"])
        XCTAssertTrue(app.buttons["Digits"].isSelected)
        // Digit-first: the armed 6 follows the switch, and letting go enters it as a note.
        bigDigit(6).tap()
        cell(1, 3).press(forDuration: 0.8)
        XCTAssertTrue(app.buttons["Notes"].isSelected)
        XCTAssertEqual(cell(1, 3).label, "Row 1, column 3, notes 6")

        // Back to Digits, then to Center (the last note mode used) rather than Notes.
        cell(2, 3).press(forDuration: 0.8)
        XCTAssertTrue(app.buttons["Digits"].isSelected)
        XCTAssertTrue(cell(2, 3).label.hasPrefix("Row 2, column 3, 6"), "back to values: \(cell(2, 3).label)")
        app.buttons["Center"].tap()
        app.buttons["Digits"].tap()
        cell(1, 4).press(forDuration: 0.8)
        XCTAssertTrue(app.buttons["Center"].isSelected, "returns to the last note mode")
        XCTAssertEqual(cell(1, 4).label, "Row 1, column 4, centered notes 6")
    }
}
