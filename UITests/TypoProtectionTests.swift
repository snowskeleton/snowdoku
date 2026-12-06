import XCTest

/// Typo protection: a digit can't be typed over another, a digit the mistake mode would mark (any
/// wrong digit when checking against the solution, a repeat with Rule conflicts) waits for the next
/// move before it's marked, and entering the digit just placed again undoes it, notes and all.
/// Each can be switched off.
final class TypoProtectionTests: XCTestCase {
    // Row 1 is 5 3 . . 7 . . . . and solves to 5 3 4 6 7 8 9 1 2. Row 1, column 3 takes 4;
    // 1 or 2 there are wrong but break no rule.
    var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
    }

    func launch(_ extra: [String] = [], mistakeMode: String = "solution") {
        app = XCUIApplication.forTesting()
        app.launchArguments = ["-padLayout", "twoPads", "-puzzle", BoardInputTests.puzzle, "-mistakeMode", mistakeMode, "-noteNotation", "manual"] + extra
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

    /// Arms a big digit (if it isn't already) and taps a cell with it.
    func enter(_ d: Int, _ r: Int, _ c: Int) {
        if !bigDigit(d).isSelected { bigDigit(d).tap() }
        cell(r, c).tap()
    }

    func testDigitsCantBeTypedOverEachOther() {
        launch()
        enter(4, 1, 3)
        XCTAssertEqual(cell(1, 3).label, "Row 1, column 3, 4")
        enter(6, 1, 3)
        XCTAssertEqual(cell(1, 3).label, "Row 1, column 3, 4", "a 6 doesn't replace the 4")

        // Cell first, too.
        bigDigit(6).tap()
        XCTAssertFalse(bigDigit(6).isSelected)
        cell(1, 3).tap()
        bigDigit(6).tap()
        XCTAssertEqual(cell(1, 3).label, "Row 1, column 3, 4")

        // Clear it first, then any digit goes in.
        enter(4, 1, 3)
        XCTAssertEqual(cell(1, 3).label, "Row 1, column 3, empty")
        enter(1, 1, 3)
        XCTAssertTrue(cell(1, 3).label.hasPrefix("Row 1, column 3, 1"), cell(1, 3).label)
    }

    func testOverwritingWorksWhenSwitchedOff() {
        launch(["-protectValues", "NO"])
        enter(4, 1, 3)
        enter(6, 1, 3)
        XCTAssertTrue(cell(1, 3).label.hasPrefix("Row 1, column 3, 6"), cell(1, 3).label)
    }

    func testWrongDigitIsMarkedOnlyWhenTheNextMoveIsTried() {
        launch()
        enter(2, 1, 3)
        XCTAssertEqual(cell(1, 3).label, "Row 1, column 3, 2", "not marked yet")

        // The next move elsewhere is stopped, and the 2 is marked.
        enter(6, 1, 4)
        XCTAssertEqual(cell(1, 4).label, "Row 1, column 4, empty", "the move was stopped")
        XCTAssertEqual(cell(1, 3).label, "Row 1, column 3, 2, mistake")

        // After that, play goes on.
        enter(6, 1, 4)
        XCTAssertEqual(cell(1, 4).label, "Row 1, column 4, 6")
    }

    func testFixingAWrongDigitFirstNeverMarksIt() {
        launch()
        enter(2, 1, 3)
        enter(2, 1, 3)
        XCTAssertEqual(cell(1, 3).label, "Row 1, column 3, empty")
        enter(4, 1, 3)
        enter(6, 1, 4)
        XCTAssertEqual(cell(1, 3).label, "Row 1, column 3, 4")
        XCTAssertEqual(cell(1, 4).label, "Row 1, column 4, 6", "nothing was waiting to stop this move")
    }

    /// With Rule conflicts, a digit that repeats in its row waits a move like any other mistake.
    func testRuleConflictIsMarkedOnlyWhenTheNextMoveIsTried() {
        launch(mistakeMode: "conflicts")
        enter(4, 1, 3)
        enter(4, 1, 4)
        XCTAssertEqual(cell(1, 4).label, "Row 1, column 4, 4", "not marked yet")
        XCTAssertEqual(cell(1, 3).label, "Row 1, column 3, 4", "nor the 4 it repeats")

        enter(1, 1, 8)
        XCTAssertEqual(cell(1, 8).label, "Row 1, column 8, empty", "the move was stopped")
        XCTAssertEqual(cell(1, 4).label, "Row 1, column 4, 4, mistake")
        XCTAssertEqual(cell(1, 3).label, "Row 1, column 3, 4, mistake")

        enter(1, 1, 8)
        XCTAssertEqual(cell(1, 8).label, "Row 1, column 8, 1")
    }

    /// With Rule conflicts, a wrong digit that breaks no rule is never marked, so nothing waits.
    func testRuleConflictsDontHoldADigitThatBreaksNoRule() {
        launch(mistakeMode: "conflicts")
        enter(2, 1, 3)
        enter(6, 1, 4)
        XCTAssertEqual(cell(1, 4).label, "Row 1, column 4, 6", "the next move goes ahead")
        XCTAssertEqual(cell(1, 3).label, "Row 1, column 3, 2")
    }

    func testWrongDigitIsMarkedAtOnceWhenSwitchedOff() {
        launch(["-delayMistakes", "NO"])
        enter(2, 1, 3)
        XCTAssertEqual(cell(1, 3).label, "Row 1, column 3, 2, mistake")
    }

    func testEnteringTheSameDigitAgainBringsBackItsNotes() {
        launch()
        app.buttons["Note 4"].tap()
        cell(1, 4).tap()
        XCTAssertEqual(cell(1, 4).label, "Row 1, column 4, notes 4")
        enter(4, 1, 3)
        XCTAssertEqual(cell(1, 4).label, "Row 1, column 4, empty", "placing the 4 cleared its note")
        cell(1, 3).tap()
        XCTAssertEqual(cell(1, 3).label, "Row 1, column 3, empty")
        XCTAssertEqual(cell(1, 4).label, "Row 1, column 4, notes 4", "and taking it back restored it")
    }

    /// Show mistakes in notes: a note whose digit is already placed in its row, column or box is
    /// marked (and drawn red), as digits come and go; never with mistakes off.
    func testNotesThatBreakARuleAreMarked() {
        launch(["-showNoteMistakes", "YES", "-autoRemoveNotes", "NO"])
        for d in [4, 6] {
            app.buttons["Note \(d)"].tap()
            cell(1, 4).tap()
        }
        XCTAssertEqual(cell(1, 4).label, "Row 1, column 4, notes 4 6, mistake 4", "column 4 already has a 4")
        app.buttons["Note 8"].tap()
        cell(1, 6).tap()
        XCTAssertEqual(cell(1, 6).label, "Row 1, column 6, notes 8")
        enter(8, 1, 4)
        XCTAssertEqual(cell(1, 6).label, "Row 1, column 6, notes 8, mistake 8", "placing an 8 in its row makes it one")
        app.buttons["Undo"].tap()
        XCTAssertEqual(cell(1, 6).label, "Row 1, column 6, notes 8")
    }

    func testNotesAreNotMarkedWithMistakesOff() {
        launch(["-showNoteMistakes", "YES"], mistakeMode: "off")
        app.buttons["Note 4"].tap()
        cell(1, 4).tap()
        XCTAssertEqual(cell(1, 4).label, "Row 1, column 4, notes 4")
    }

    /// The wrong-digits hint goes back to the last board with no wrong digit, notes and all,
    /// rather than only clearing the wrong cells.
    func testWrongValuesHintGoesBackToTheLastCorrectBoard() {
        launch(["-delayMistakes", "NO"])
        enter(4, 1, 3)
        app.buttons["Note 6"].tap()
        cell(1, 4).tap()
        enter(1, 1, 7)                       // wrong: row 1, column 7 takes 9
        enter(6, 1, 4)                       // right, and clears the 6 note
        enter(8, 1, 6)                       // right
        app.buttons["Hint"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["R1C7 has the wrong value. The last board without it was 3 moves ago."].waitForExistence(timeout: 5)
                      || app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "3 moves ago")).firstMatch.exists)
        app.buttons["Go back"].tap()
        XCTAssertEqual(cell(1, 7).label, "Row 1, column 7, empty")
        XCTAssertEqual(cell(1, 6).label, "Row 1, column 6, empty")
        XCTAssertEqual(cell(1, 4).label, "Row 1, column 4, notes 6", "the note came back")
        XCTAssertEqual(cell(1, 3).label, "Row 1, column 3, 4", "moves before the mistake stay")
    }

    func testEnteringTheSameDigitAgainOnlyErasesWhenSwitchedOff() {
        launch(["-reenterUndoes", "NO"])
        app.buttons["Note 4"].tap()
        cell(1, 4).tap()
        enter(4, 1, 3)
        cell(1, 3).tap()
        XCTAssertEqual(cell(1, 3).label, "Row 1, column 3, empty")
        XCTAssertEqual(cell(1, 4).label, "Row 1, column 4, empty")
    }
}
