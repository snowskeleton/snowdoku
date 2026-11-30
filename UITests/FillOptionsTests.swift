import XCTest

/// Fill: a tap toggles it (fill, then take Fill's notes back out); a long press offers
/// Fill All Notes, Clear All Notes and Cancel, and never toggles Fill as well.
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

    func longPressFill(_ name: String) {
        app.buttons[name].press(forDuration: 1.2)
        XCTAssertTrue(app.buttons["Fill All Notes"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Clear All Notes"].exists)
        XCTAssertTrue(app.buttons["Cancel"].exists)
    }

    func testTapTogglesFill() {
        launch("onePad")
        app.buttons["Fill"].tap()
        XCTAssertEqual(cell(2, 3).label, filled)
        app.buttons["Unfill"].tap()
        XCTAssertEqual(cell(2, 3).label, empty)
        XCTAssertTrue(app.buttons["Fill"].exists)
    }

    func testCancelChangesNothing() {
        launch("onePad")
        longPressFill("Fill")
        app.buttons["Cancel"].tap()
        XCTAssertEqual(cell(2, 3).label, empty, "the long press didn't also fill")
        app.buttons["Fill"].tap()
        XCTAssertEqual(cell(2, 3).label, filled, "the next tap still works")
    }

    func testFillAllWhileUnfillIsOffered() {
        launch("onePad")
        app.buttons["Fill"].tap()
        cell(2, 3).tap()
        app.buttons["Notes"].tap()
        app.buttons["Note 4"].tap()   // removes the 4
        XCTAssertEqual(cell(2, 3).label, "Row 2, column 3, notes 2 7")
        longPressFill("Unfill")
        app.buttons["Fill All Notes"].tap()
        XCTAssertEqual(cell(2, 3).label, filled)
    }

    func testClearAllRemovesEveryNoteTwoPads() {
        launch("twoPads")
        app.buttons["Fill"].tap()
        XCTAssertEqual(cell(2, 3).label, filled)
        longPressFill("Unfill")
        app.buttons["Clear All Notes"].tap()
        XCTAssertEqual(cell(2, 3).label, empty)
        XCTAssertEqual(cell(9, 1).label, "Row 9, column 1, empty")
        app.buttons["Undo"].tap()
        XCTAssertEqual(cell(2, 3).label, filled, "one undo step brings them back")
    }
}
