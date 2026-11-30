import XCTest

/// Smart Grid → Smart Entry: tapping a note the player's notes have proved (the cell's
/// last note after others were removed, or the last note of its digit in a row, column or box
/// that was worked out) enters it as a digit. Nothing fills by itself, never in another cell, and
/// a note the previous tap added comes back out. Positions are in `BoardInputTests.puzzle`; Fill gives every empty cell its candidates.
final class SmartEntryTests: XCTestCase {
    var app: XCUIApplication!

    override func setUp() { continueAfterFailure = false }

    func launch(_ layout: String = "twoPads", fill: Bool = true) {
        app = XCUIApplication.forTesting()
        app.launchArguments = ["-padLayout", layout, "-puzzle", BoardInputTests.puzzle,
                               "-noteNotation", "manual", "-smartEntry", fill ? "YES" : "NO"]
        app.launch()
        XCTAssertTrue(cell(1, 3).waitForExistence(timeout: 10))
    }

    func cell(_ r: Int, _ c: Int) -> XCUIElement {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH %@", "Row \(r), column \(c),"))
            .firstMatch
    }

    func label(_ r: Int, _ c: Int) -> String { cell(r, c).label }

    /// Two pads: arm a notes-pad digit, tap the cell, disarm.
    func tapNote(_ d: Int, _ r: Int, _ c: Int) {
        app.buttons["Note \(d)"].tap()
        cell(r, c).tap()
        app.buttons["Note \(d)"].tap()
    }

    // MARK: Naked singles

    func testTappingTheLastNoteLeftEntersIt() {
        launch()
        app.buttons["Fill"].tap()
        XCTAssertEqual(label(2, 3), "Row 2, column 3, notes 2 4 7")
        tapNote(4, 2, 3)
        tapNote(7, 2, 3)
        XCTAssertEqual(label(2, 3), "Row 2, column 3, notes 2", "one note left: nothing fills by itself")
        tapNote(2, 2, 3)
        XCTAssertEqual(label(2, 3), "Row 2, column 3, 2", "tapping it enters it")
        XCTAssertEqual(label(2, 2), "Row 2, column 2, notes 4 7", "and clears its peers' 2s")
    }

    func testASecondTapOnANoteJustAddedTakesItBackOut() {
        launch()
        // Box 1 once had a 1 in r1c3, so a 1 in r3c1 is the box's last one: earned.
        tapNote(1, 1, 3)
        tapNote(1, 1, 3)
        app.buttons["Note 1"].tap()
        cell(3, 1).tap()
        XCTAssertEqual(label(3, 1), "Row 3, column 1, notes 1")
        cell(3, 1).tap()
        XCTAssertEqual(label(3, 1), "Row 3, column 1, empty", "a stray touch and a quick tap to clear it enter nothing")
        cell(3, 1).tap()
        cell(9, 1).tap()   // another move in between
        XCTAssertEqual(label(3, 1), "Row 3, column 1, notes 1")
        cell(3, 1).tap()
        XCTAssertEqual(label(3, 1), "Row 3, column 1, 1", "tapped later, it's earned")
    }

    func testAFirstNoteIsNotTheLastOne() {
        launch()
        tapNote(1, 3, 1)
        tapNote(2, 9, 7)   // another move, outside r3c1's houses
        tapNote(1, 3, 1)
        XCTAssertEqual(label(3, 1), "Row 3, column 1, empty", "nothing else in its houses was ever noted")
    }

    func testCellFirstNoteEntry() {
        launch()
        app.buttons["Fill"].tap()
        cell(2, 3).tap()
        app.buttons["Note 4"].tap()
        app.buttons["Note 7"].tap()
        XCTAssertEqual(label(2, 3), "Row 2, column 3, notes 2")
        app.buttons["Note 2"].tap()
        XCTAssertEqual(label(2, 3), "Row 2, column 3, 2")
    }

    // MARK: Hidden singles

    func testRemovingANoteNeverFillsAnotherCell() {
        launch()
        app.buttons["Fill"].tap()
        // Row 3's 1s are r3c1 and r3c7. Taking r3c7's out leaves r3c1 the row's only 1, but
        // it stays a note until the player taps it.
        tapNote(1, 3, 7)
        XCTAssertEqual(label(3, 7), "Row 3, column 7, notes 3 4 5 7")
        XCTAssertEqual(label(3, 1), "Row 3, column 1, notes 1 2")
        tapNote(1, 3, 1)
        XCTAssertEqual(label(3, 1), "Row 3, column 1, 1", "the row's only 1, tapped")
    }

    func testHiddenSingleInAColumn() {
        launch()
        app.buttons["Fill"].tap()
        // Column 2's 4s are r2c2 and r9c2.
        tapNote(4, 2, 2)
        XCTAssertEqual(label(9, 2), "Row 9, column 2, notes 1 2 4 5")
        tapNote(4, 9, 2)
        XCTAssertEqual(label(9, 2), "Row 9, column 2, 4")
    }

    func testHiddenSingleInABox() {
        launch()
        app.buttons["Fill"].tap()
        // Box 6's 2s are r4c8 and r5c8.
        tapNote(2, 5, 8)
        XCTAssertEqual(label(4, 8), "Row 4, column 8, notes 2 4 5 9")
        tapNote(2, 4, 8)
        XCTAssertEqual(label(4, 8), "Row 4, column 8, 2")
    }

    func testAHiddenSingleRightAfterFill() {
        launch()
        app.buttons["Fill"].tap()
        // r5c3 is box 4's only 6 from the start.
        tapNote(6, 5, 3)
        XCTAssertEqual(label(5, 3), "Row 5, column 3, 6")
    }

    func testThePenultimateNoteOfADigitInABoxComesOut() {
        launch()
        // One digit at a time: only 2s noted, three of them in box 1.
        app.buttons["Note 2"].tap()
        cell(1, 3).tap(); cell(2, 2).tap(); cell(3, 1).tap()
        app.buttons["Note 2"].tap()
        tapNote(2, 2, 2)
        XCTAssertEqual(label(2, 2), "Row 2, column 2, empty")
        tapNote(2, 1, 3)
        XCTAssertEqual(label(1, 3), "Row 1, column 3, empty", "the penultimate 2 comes out")
        tapNote(2, 3, 1)
        XCTAssertEqual(label(3, 1), "Row 3, column 1, 2", "the last 2 left in the box goes in")
    }

    // MARK: Setting, undo, one pad

    func testOffTapsOnlyToggle() {
        launch(fill: false)
        app.buttons["Fill"].tap()
        tapNote(1, 3, 7)
        tapNote(1, 3, 1)
        XCTAssertEqual(label(3, 1), "Row 3, column 1, notes 2")
        tapNote(4, 2, 3)
        tapNote(7, 2, 3)
        tapNote(2, 2, 3)
        XCTAssertEqual(label(2, 3), "Row 2, column 3, empty")
    }

    func testUndoTakesBackTheDigitAndRestoresTheNotes() {
        launch()
        app.buttons["Fill"].tap()
        tapNote(1, 3, 7)
        tapNote(1, 3, 1)
        XCTAssertEqual(label(3, 1), "Row 3, column 1, 1")
        app.buttons["Undo"].tap()
        XCTAssertEqual(label(3, 1), "Row 3, column 1, notes 1 2")
        XCTAssertEqual(label(3, 7), "Row 3, column 7, notes 3 4 5 7", "only the fill is undone")
    }

    func testOnePadNotesModeArmedDigit() {
        launch("onePad")
        app.buttons["Fill"].tap()
        app.buttons["Notes"].tap()
        app.buttons["Note 4"].tap()   // nothing selected: arms the 4
        cell(2, 2).tap()
        XCTAssertEqual(label(9, 2), "Row 9, column 2, notes 1 2 4 5")
        cell(9, 2).tap()
        XCTAssertEqual(label(9, 2), "Row 9, column 2, 4")
    }

    func testOnePadCenterModeSelectedCell() {
        launch("onePad")
        app.buttons["Fill"].tap()
        cell(2, 3).tap()
        app.buttons["Center"].tap()
        app.buttons["Center note 4"].tap()
        app.buttons["Center note 7"].tap()
        app.buttons["Center note 2"].tap()
        XCTAssertEqual(label(2, 3), "Row 2, column 3, 2")
    }

    func testOnePadDigitsModeIsUnchanged() {
        launch("onePad")
        app.buttons["Fill"].tap()
        cell(3, 1).tap()
        XCTAssertEqual(label(3, 1), "Row 3, column 1, notes 1 2")
    }

    // MARK: Settings

    func testTheSettingLivesOnTheSmartGridPage() {
        app = XCUIApplication.forTesting()
        app.launch()
        XCTAssertTrue(app.tab("Settings").waitForExistence(timeout: 10))
        app.tab("Settings").tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.switches["Smart Entry"].exists)
        XCTAssertFalse(app.switches["Don't type over digits"].exists, "typo protection moved")
        app.scroll(to: app.buttons["Smart Grid"]).tap()
        XCTAssertTrue(app.navigationBars["Smart Grid"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Note style"].exists || app.staticTexts["Note style"].exists)
        XCTAssertTrue(app.switches["Don't type over digits"].exists)
        XCTAssertTrue(app.switches["Remove notes when placing a digit"].exists)
        XCTAssertTrue(app.scroll(to: app.switches["Offer to finish obvious endgames"]).exists)
        app.scroll(to: app.buttons["Smart Entry, On"]).tap()
        XCTAssertTrue(app.navigationBars["Smart Entry"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.switches["Smart Entry"].value as? String, "1", "on by default")
    }
}
