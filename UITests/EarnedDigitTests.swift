import XCTest

/// Smart Grid → Fill in earned digits: a note toggle that leaves the player's notes forcing a digit
/// (one note left in the cell, or one spot left for the digit in a fully noted row, column or box)
/// enters it. Positions are in `BoardInputTests.puzzle`; Fill gives every empty cell its candidates.
final class EarnedDigitTests: XCTestCase {
    var app: XCUIApplication!

    override func setUp() { continueAfterFailure = false }

    func launch(_ layout: String = "twoPads", fill: Bool = true) {
        app = XCUIApplication()
        app.launchArguments = ["-padLayout", layout, "-puzzle", BoardInputTests.puzzle,
                               "-noteNotation", "manual", "-fillEarnedDigits", fill ? "YES" : "NO"]
        app.launch()
        XCTAssertTrue(cell(1, 3).waitForExistence(timeout: 10))
    }

    func cell(_ r: Int, _ c: Int) -> XCUIElement {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH %@", "Row \(r), column \(c),"))
            .firstMatch
    }

    func label(_ r: Int, _ c: Int) -> String { cell(r, c).label }

    /// Two pads: arm a notes-pad digit, then tap the cell.
    func removeNote(_ d: Int, _ r: Int, _ c: Int) {
        app.buttons["Note \(d)"].tap()
        cell(r, c).tap()
        app.buttons["Note \(d)"].tap()   // disarm
    }

    // MARK: Naked singles

    func testRemovingNotesDownToOneFillsTheCell() {
        launch()
        app.buttons["Fill"].tap()
        XCTAssertEqual(label(2, 3), "Row 2, column 3, notes 2 4 7")
        removeNote(4, 2, 3)
        XCTAssertEqual(label(2, 3), "Row 2, column 3, notes 2 7", "two notes left: nothing filled")
        removeNote(7, 2, 3)
        XCTAssertEqual(label(2, 3), "Row 2, column 3, 2", "one note left: it goes in")
        XCTAssertEqual(label(2, 2), "Row 2, column 2, notes 4 7", "and clears its peers' 2s")
    }

    func testALoneFirstNoteStaysANote() {
        launch()
        app.buttons["Note 1"].tap()
        cell(3, 1).tap()
        XCTAssertEqual(label(3, 1), "Row 3, column 1, notes 1")
    }

    func testCellFirstNoteEntryFillsToo() {
        launch()
        app.buttons["Fill"].tap()
        cell(2, 3).tap()
        app.buttons["Note 4"].tap()
        app.buttons["Note 7"].tap()
        XCTAssertEqual(label(2, 3), "Row 2, column 3, 2")
    }

    // MARK: Hidden singles

    func testHiddenSingleInARow() {
        launch()
        app.buttons["Fill"].tap()
        // Row 3's 1s are r3c1 and r3c7; box 3 and column 7 still have other 1s.
        removeNote(1, 3, 7)
        XCTAssertEqual(label(3, 7), "Row 3, column 7, notes 3 4 5 7")
        XCTAssertEqual(label(3, 1), "Row 3, column 1, 1")
    }

    func testHiddenSingleInAColumn() {
        launch()
        app.buttons["Fill"].tap()
        // Column 2's 4s are r2c2 and r9c2.
        removeNote(4, 2, 2)
        XCTAssertEqual(label(9, 2), "Row 9, column 2, 4")
    }

    func testHiddenSingleInABox() {
        launch()
        app.buttons["Fill"].tap()
        // Box 6's 2s are r4c8 and r5c8.
        removeNote(2, 5, 8)
        XCTAssertEqual(label(4, 8), "Row 4, column 8, 2")
    }

    func testAddingTheOnlySpotForADigitFillsIt() {
        launch()
        app.buttons["Fill"].tap()
        // r5c3 is the only 6 in its box. Taking the 6 out leaves no 6 there (nothing to fill);
        // putting it back makes it the box's only spot again, now marked by the player.
        app.buttons["Note 6"].tap()
        cell(5, 3).tap()
        XCTAssertEqual(label(5, 3), "Row 5, column 3, notes 2 5 9")
        cell(5, 3).tap()
        XCTAssertEqual(label(5, 3), "Row 5, column 3, 6")
    }

    func testAHouseWithAnUnnotedCellIsNotWorkedOut() {
        launch()
        app.buttons["Fill"].tap()
        cell(3, 4).tap()
        app.buttons["Erase"].tap()
        XCTAssertEqual(label(3, 4), "Row 3, column 4, empty")
        cell(3, 4).tap()   // deselect
        removeNote(1, 3, 7)
        XCTAssertEqual(label(3, 1), "Row 3, column 1, notes 1 2", "row 3 has an empty cell with no notes")
    }

    // MARK: Setting, undo, one pad

    func testOffFillsNothing() {
        launch(fill: false)
        app.buttons["Fill"].tap()
        removeNote(1, 3, 7)
        XCTAssertEqual(label(3, 1), "Row 3, column 1, notes 1 2")
        removeNote(4, 2, 3)
        removeNote(7, 2, 3)
        XCTAssertEqual(label(2, 3), "Row 2, column 3, notes 2")
    }

    func testOneUndoTakesBackTheNoteAndTheFill() {
        launch()
        app.buttons["Fill"].tap()
        removeNote(1, 3, 7)
        XCTAssertEqual(label(3, 1), "Row 3, column 1, 1")
        app.buttons["Undo"].tap()
        XCTAssertEqual(label(3, 1), "Row 3, column 1, notes 1 2")
        XCTAssertEqual(label(3, 7), "Row 3, column 7, notes 1 3 4 5 7")
    }

    func testOnePadNotesModeArmedDigit() {
        launch("onePad")
        app.buttons["Fill"].tap()
        app.buttons["Notes"].tap()
        app.buttons["Note 4"].tap()   // nothing selected: arms the 4
        cell(2, 2).tap()
        XCTAssertEqual(label(9, 2), "Row 9, column 2, 4")
    }

    func testOnePadCenterModeSelectedCell() {
        launch("onePad")
        app.buttons["Fill"].tap()
        cell(2, 3).tap()
        app.buttons["Center"].tap()
        app.buttons["Center note 4"].tap()
        app.buttons["Center note 7"].tap()
        XCTAssertEqual(label(2, 3), "Row 2, column 3, 2")
    }

    func testOnePadDigitsModeNeverFillsFromNotes() {
        launch("onePad")
        app.buttons["Fill"].tap()
        // Digits mode places values; it doesn't toggle notes, so nothing is earned.
        cell(3, 1).tap()
        XCTAssertEqual(label(3, 1), "Row 3, column 1, notes 1 2")
    }

    // MARK: Settings

    func testTheSettingLivesOnTheSmartGridPage() {
        app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.tab("Settings").waitForExistence(timeout: 10))
        app.tab("Settings").tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.switches["Fill in earned digits"].exists)
        XCTAssertFalse(app.switches["Don't type over digits"].exists, "typo protection moved")
        app.scroll(to: app.buttons["Smart Grid"]).tap()
        XCTAssertTrue(app.navigationBars["Smart Grid"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Note style"].exists || app.staticTexts["Note style"].exists)
        XCTAssertTrue(app.switches["Don't type over digits"].exists)
        XCTAssertTrue(app.switches["Remove notes when placing a digit"].exists)
        let toggle = app.scroll(to: app.switches["Fill in earned digits"])
        XCTAssertEqual(toggle.value as? String, "1", "on by default")
        XCTAssertTrue(app.scroll(to: app.switches["Offer to finish obvious endgames"]).exists)
    }
}
