import XCTest

/// Smart Grid → Smart Entry: pressing a digit the board and the player's eliminations prove (every
/// other digit crossed out of the cell, or every other place in a row, column or box) enters it.
/// Nothing fills by itself, never in another cell, and a stray note taken back proves nothing.
/// Pressing the digit on its cell again takes it out. With it on, the pad is just big digits that enter notes.
/// Positions are in `BoardInputTests.puzzle`; Fill gives every empty cell its candidates.
final class SmartEntryTests: XCTestCase {
    var app: XCUIApplication!
    var smart = true

    override func setUp() { continueAfterFailure = false }

    func launch(_ layout: String = "twoPads", fill: Bool = true) {
        smart = fill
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

    /// The key that enters a note: the smart pad's big digit, or the notes pad's.
    func key(_ d: Int) -> XCUIElement {
        smart ? app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "\(d),")).firstMatch : app.buttons["Note \(d)"]
    }

    /// Arm a digit's note, tap the cell, disarm.
    func tapNote(_ d: Int, _ r: Int, _ c: Int) {
        key(d).tap()
        cell(r, c).tap()
        key(d).tap()
    }

    // MARK: Tap and hold

    func testHoldingACellEntersTheArmedDigit() {
        launch()
        key(4).tap()
        cell(1, 3).press(forDuration: 0.8)
        XCTAssertEqual(label(1, 3), "Row 1, column 3, 4", "nothing proves the 4, but a hold enters it")
        cell(1, 4).tap()
        XCTAssertEqual(label(1, 4), "Row 1, column 4, notes 4", "the release didn't count as a tap: the 4 is still armed")
    }

    func testHoldingAKeyEntersItInTheSelectedCell() {
        launch()
        cell(1, 3).tap()
        key(4).press(forDuration: 0.8)
        XCTAssertEqual(label(1, 3), "Row 1, column 3, 4")
        XCTAssertFalse(key(4).isSelected, "the key's own tap was skipped, so nothing is armed")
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

    func testAStrayNoteTakenBackProvesNothing() {
        launch()
        // A 1 noted in r1c3 and taken back at once rules nothing out in box 1.
        tapNote(1, 1, 3)
        tapNote(1, 1, 3)
        key(1).tap()
        cell(3, 1).tap()
        XCTAssertEqual(label(3, 1), "Row 3, column 1, notes 1")
        cell(3, 1).tap()
        XCTAssertEqual(label(3, 1), "Row 3, column 1, empty", "a stray touch and a quick tap to clear it enter nothing")
        cell(3, 1).tap()
        cell(9, 1).tap()   // another move in between
        XCTAssertEqual(label(3, 1), "Row 3, column 1, notes 1")
        cell(3, 1).tap()
        XCTAssertEqual(label(3, 1), "Row 3, column 1, empty", "tapped later, it's still just a note")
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
        key(4).tap()
        key(7).tap()
        XCTAssertEqual(label(2, 3), "Row 2, column 3, notes 2")
        key(2).tap()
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
        key(2).tap()
        cell(1, 3).tap(); cell(2, 2).tap(); cell(3, 1).tap()
        key(2).tap()
        tapNote(2, 2, 2)
        XCTAssertEqual(label(2, 2), "Row 2, column 2, empty")
        tapNote(2, 1, 3)
        XCTAssertEqual(label(1, 3), "Row 1, column 3, empty", "the penultimate 2 comes out")
        tapNote(2, 3, 1)
        XCTAssertEqual(label(3, 1), "Row 3, column 1, empty", "r2c3 was never noted, so the last 2 noted proves nothing")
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

    func testSmartPadIsBigDigitsThatEnterNotes() {
        for layout in ["onePad", "twoPads"] {
            launch(layout)
            XCTAssertTrue(key(4).exists)
            XCTAssertFalse(app.buttons["Digits"].exists || app.buttons["Notes"].exists || app.buttons["Center"].exists, "\(layout): no mode keys")
            XCTAssertFalse(app.buttons["Note 4"].exists, "\(layout): no notes pad")
            cell(1, 3).tap()
            key(4).tap()
            XCTAssertEqual(label(1, 3), "Row 1, column 3, notes 4", "\(layout): a digit key enters a note")
            let shot = XCTAttachment(screenshot: app.screenshot())
            shot.name = "smart pad, \(layout)"; shot.lifetime = .keepAlways
            add(shot)
            app.terminate()
        }
    }

    func testOnePadArmedDigit() {
        launch("onePad")
        app.buttons["Fill"].tap()
        key(4).tap()   // nothing selected: arms the 4's note
        cell(2, 2).tap()
        XCTAssertEqual(label(9, 2), "Row 9, column 2, notes 1 2 4 5")
        cell(9, 2).tap()
        XCTAssertEqual(label(9, 2), "Row 9, column 2, 4")
    }

    func testOnePadSelectedCell() {
        launch("onePad")
        app.buttons["Fill"].tap()
        cell(2, 3).tap()
        key(4).tap()
        key(7).tap()
        key(2).tap()
        XCTAssertEqual(label(2, 3), "Row 2, column 3, 2")
    }

    func testTheDigitsKeyTakesOutTheDigitItEntered() {
        launch("onePad")
        app.buttons["Fill"].tap()
        cell(5, 3).tap()
        key(6).tap()
        XCTAssertEqual(label(5, 3), "Row 5, column 3, 6", "box 4's only 6")
        key(6).tap()   // the cell is still selected
        XCTAssertTrue(label(5, 3).hasPrefix("Row 5, column 3, notes"), "the same key on it takes it back out")
        XCTAssertFalse(label(5, 3).contains("6"), "note and all")
        key(6).tap()
        XCTAssertTrue(label(5, 3).hasSuffix(" 6") || label(5, 3).contains(" 6 "), "then it's only a note")
        key(6).tap()
        XCTAssertEqual(label(5, 3), "Row 5, column 3, 6", "and the next press enters it again")
    }

    func testDrillsKeepTheSwitch() {
        app = XCUIApplication.forTesting()
        app.launchArguments = ["-padLayout", "onePad", "-drill", "pointing", "-smartEntry", "YES"]
        app.launch()
        XCTAssertTrue(app.buttons["Digits"].waitForExistence(timeout: 10), "drills have no Smart Entry, so they keep the switch")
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
        app.launchEnvironment["SNOWDOKU_CLASSIC_PADS"] = nil   // the real defaults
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
