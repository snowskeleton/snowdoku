import XCTest

/// The control panel: the mode switch (a single set of digits with a Digits / Notes / Center switch),
/// and keys the player hides.
final class PadLayoutTests: XCTestCase {
    var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication.forTesting()
        app.launchArguments = ["-puzzle", BoardInputTests.puzzle, "-padLayout", "onePad"]
        app.launch()
        XCTAssertTrue(app.buttons["Digits"].waitForExistence(timeout: 10))
    }

    func cell(_ r: Int, _ c: Int) -> XCUIElement {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH %@", "Row \(r), column \(c),"))
            .firstMatch
    }

    func bigDigit(_ d: Int) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "\(d),")).firstMatch
    }

    func testOnePadSwitchesBetweenValuesAndNotes() {
        XCTAssertFalse(app.buttons["Note 4"].exists, "one pad: no separate notes pad")
        XCTAssertFalse(app.buttons["Erase"].exists, "one pad drops Erase")
        let undo = app.buttons["Undo"], hint = app.buttons["Hint"]
        XCTAssertTrue(undo.exists && app.buttons["Redo"].exists && hint.exists)
        XCTAssertGreaterThan(undo.frame.minX, app.buttons["Center"].frame.maxX, "actions come after the mode keys")
        if undo.frame.minY == app.buttons["Digits"].frame.minY && hint.frame.minY == undo.frame.minY {
            XCTAssertGreaterThan(hint.frame.minX, undo.frame.maxX, "wide: one row of keys")
        } else {
            XCTAssertGreaterThan(hint.frame.minY, undo.frame.maxY, "narrow: actions are the pad's last column")
        }
        cell(1, 3).tap()
        bigDigit(4).tap()
        XCTAssertEqual(cell(1, 3).label, "Row 1, column 3, 4")

        app.buttons["Notes"].tap()
        XCTAssertTrue(app.buttons["Notes"].isSelected)
        cell(1, 4).tap()
        app.buttons["Note 6"].tap()
        app.buttons["Note 8"].tap()
        XCTAssertEqual(cell(1, 4).label, "Row 1, column 4, notes 6 8", "Notes mode enters notes and keeps the selection")
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "one pad, notes"; shot.lifetime = .keepAlways
        add(shot)

        // Digit-first: an armed digit follows the switch.
        cell(1, 4).tap() // deselect
        app.buttons["Note 9"].tap()
        cell(1, 6).tap()
        XCTAssertEqual(cell(1, 6).label, "Row 1, column 6, notes 9")
        app.buttons["Digits"].tap()
        cell(1, 7).tap()
        XCTAssertEqual(cell(1, 7).label, "Row 1, column 7, 9", "switching to Digits makes the armed 9 a value")
    }

    /// A digit with all nine placed looks finished on the notes keys too, not only on the big ones.
    func testFinishedDigitsShowInNotesMode() {
        app.terminate()
        app.launchArguments = ["-puzzle", BoardInputTests.puzzle, "-padLayout", "onePad", "-prefill", "6", "-leaveOnes"]
        app.launch()
        XCTAssertTrue(app.buttons["Digits"].waitForExistence(timeout: 10))
        XCTAssertEqual(bigDigit(5).value as? String, "finished")
        XCTAssertNotEqual(bigDigit(1).value as? String, "finished")
        app.buttons["Notes"].tap()
        XCTAssertEqual(app.buttons["Note 5"].value as? String, "finished", "Notes mode still shows the 5 is done")
        XCTAssertNotEqual(app.buttons["Note 1"].value as? String, "finished")
        app.buttons["Center"].tap()
        XCTAssertEqual(app.buttons["Center note 5"].value as? String, "finished")
    }

    func testCenterNotesAreDrawnPerCell() {
        app.buttons["Center"].tap()
        cell(1, 3).tap()
        app.buttons["Center note 1"].tap()
        app.buttons["Center note 2"].tap()
        XCTAssertEqual(cell(1, 3).label, "Row 1, column 3, centered notes 1 2")

        // Grid notes elsewhere stay in the grid.
        cell(1, 4).tap()
        app.buttons["Notes"].tap()
        app.buttons["Note 6"].tap()
        XCTAssertEqual(cell(1, 4).label, "Row 1, column 4, notes 6")
        XCTAssertEqual(cell(1, 3).label, "Row 1, column 3, centered notes 1 2")

        // Adding a grid note to the centered cell switches it to the grid; undo switches it back.
        cell(1, 3).tap()
        app.buttons["Note 4"].tap()
        XCTAssertEqual(cell(1, 3).label, "Row 1, column 3, notes 1 2 4")
        app.buttons["Undo"].tap()
        XCTAssertEqual(cell(1, 3).label, "Row 1, column 3, centered notes 1 2")

        // With a cell selected, the mode buttons restyle its notes (undoably).
        cell(1, 4).tap()
        app.buttons["Center"].tap()
        XCTAssertEqual(cell(1, 4).label, "Row 1, column 4, centered notes 6", "Center restyles the selected cell")
        app.buttons["Notes"].tap()
        XCTAssertEqual(cell(1, 4).label, "Row 1, column 4, notes 6", "Notes restyles it back")
        app.buttons["Undo"].tap()
        XCTAssertEqual(cell(1, 4).label, "Row 1, column 4, centered notes 6")

        app.buttons["Center"].tap()
        Thread.sleep(forTimeInterval: 0.5) // let the key's highlight settle for the screenshot
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "center notes"; shot.lifetime = .keepAlways
        add(shot)
    }

    /// Every number pad has the same actions in the same place; a hidden key leaves the panel.
    func testHiddenKeysLeaveThePanel() {
        for layout in ["onePad", "twoPads"] {
            app.terminate()
            app.launchArguments = ["-puzzle", BoardInputTests.puzzle, "-padLayout", layout, "-panelShows.hint", "NO", "-panelShows.highlight", "NO"]
            app.launch()
            XCTAssertTrue(app.buttons["Undo"].waitForExistence(timeout: 10), layout)
            XCTAssertTrue(app.buttons["Redo"].exists && app.buttons["Game menu"].exists, layout)
            XCTAssertFalse(app.buttons["Hint"].exists, "\(layout): Hint hidden")
            XCTAssertFalse(app.buttons["Highlight"].exists, "\(layout): highlighter hidden")
            XCTAssertFalse(app.buttons["Erase"].exists, "\(layout): no Erase in any pad")
            XCTAssertGreaterThan(app.buttons["Redo"].frame.minY, app.buttons["Undo"].frame.minY - 1, layout)
        }
    }
}
