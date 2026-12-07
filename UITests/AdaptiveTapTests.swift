import XCTest

/// With a digit armed, notes make likely cells easier to hit near their edges, the way a phone
/// keyboard quietly enlarges the likely next letter. The grid never changes; only the hit regions do.
final class AdaptiveTapTests: XCTestCase {
    var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
    }

    func launch(_ extra: [String] = []) {
        app = XCUIApplication.forTesting()
        app.launchArguments = ["-padLayout", "twoPads", "-puzzle", BoardInputTests.puzzle] + extra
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

    /// Row 1, columns 8 and 9: one noted 4, the other noted 2. Then the big 2 is armed.
    func setUpNotes() {
        app.buttons["Note 4"].tap()
        cell(1, 8).tap()
        app.buttons["Note 2"].tap()
        cell(1, 9).tap()
        XCTAssertEqual(cell(1, 8).label, "Row 1, column 8, notes 4")
        XCTAssertEqual(cell(1, 9).label, "Row 1, column 9, notes 2")
        bigDigit(2).tap()
    }

    /// The reported miss: a tap just inside the edge of the cell noted only 4, next to the cell
    /// noted 2, puts the armed 2 where its note is.
    func testNearMissGoesToTheNotedCell() {
        launch()
        setUpNotes()
        cell(1, 8).coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.5)).tap()
        XCTAssertTrue(cell(1, 9).label.hasPrefix("Row 1, column 9, 2"), "the 2 went to its note: \(cell(1, 9).label)")
        XCTAssertEqual(cell(1, 8).label, "Row 1, column 8, notes 4", "the 4-noted cell is untouched")
    }

    /// A tap well inside a cell always goes to that cell, however unlikely.
    func testTapWellInsideStaysExact() {
        launch()
        setUpNotes()
        cell(1, 8).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(cell(1, 8).label.hasPrefix("Row 1, column 8, 2"), "placed where tapped: \(cell(1, 8).label)")
    }

    /// The Settings toggle turns it off: the same near-edge tap is exact again.
    func testOffInSettings() {
        launch(["-adaptiveTaps", "NO"])
        setUpNotes()
        cell(1, 8).coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.5)).tap()
        XCTAssertTrue(cell(1, 8).label.hasPrefix("Row 1, column 8, 2"), "placed where tapped: \(cell(1, 8).label)")
    }
}
