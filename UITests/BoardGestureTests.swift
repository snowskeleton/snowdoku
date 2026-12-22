import XCTest

/// Touches reach the right cells: taps all over the board, a drag across a row, a long press, and
/// the near-miss tap that adaptive targets steer. What each gesture then does to the board is
/// logic, tested in `SnowdokuTests` and the engine; these only check that the gestures arrive.
@MainActor final class BoardGestureTests: XCTestCase {
    /// Row 1 is 5 3 . . 7 . . . .; r9c9 is a given 9.
    static let puzzle = "530070000600195000098000060800060003400803001700020006060000280000419005000080079"
    var app: XCUIApplication!

    override func setUp() { continueAfterFailure = false }

    func launch(_ extra: [String] = []) {
        app = XCUIApplication.forTesting()
        app.launchArguments = ["-padLayout", "twoPads", "-noteNotation", "manual", "-puzzle", Self.puzzle] + extra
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

    /// Taps in every corner and the middle land on their own cells; a drag notes each empty cell
    /// it crosses; a long press on a cell with a big digit armed switches it to the notes pad.
    func testTapsDragsAndLongPressLandOnTheirCells() {
        launch()
        app.buttons["Note 4"].tap()
        for (r, c) in [(1, 3), (1, 9), (9, 1), (5, 5), (8, 8)] {
            cell(r, c).tap()
            XCTAssertEqual(cell(r, c).label, "Row \(r), column \(c), notes 4", "the tap landed on r\(r)c\(c)")
        }
        app.buttons["Note 4"].tap()

        app.buttons["Note 1"].tap()
        cell(2, 2).press(forDuration: 0.1, thenDragTo: cell(2, 3))
        XCTAssertEqual(cell(2, 2).label, "Row 2, column 2, notes 1")
        XCTAssertEqual(cell(2, 3).label, "Row 2, column 3, notes 1")
        XCTAssertEqual(cell(2, 4).label, "Row 2, column 4, 1, given", "the drag stops where the finger does")
        app.buttons["Note 1"].tap()

        bigDigit(6).tap()
        cell(3, 1).press(forDuration: 0.8)
        XCTAssertTrue(app.buttons["Note 6"].isSelected, "the long press moved the armed 6 to the notes pad")
        XCTAssertEqual(cell(3, 1).label, "Row 3, column 1, notes 6")
    }

    /// A finger tap just inside the edge of a cell noted only 4, beside a cell noted 2, puts the armed
    /// 2 in the noted cell (adaptive tap targets); a tap in the middle of a cell always stays there.
    func testANearMissGoesToTheLikelyCell() {
        launch()
        app.buttons["Note 4"].tap()
        cell(1, 8).tap()
        app.buttons["Note 2"].tap()
        cell(1, 9).tap()
        bigDigit(2).tap()
        cell(1, 8).coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.5)).tap()
        XCTAssertTrue(cell(1, 9).label.hasPrefix("Row 1, column 9, 2"), "the 2 went to its note: \(cell(1, 9).label)")
        XCTAssertEqual(cell(1, 8).label, "Row 1, column 8, notes 4")
        cell(1, 8).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(cell(1, 8).label.hasPrefix("Row 1, column 8, 2"), "a tap in the middle stays put: \(cell(1, 8).label)")
    }
}
