import XCTest

/// Helpers shared by the campaign test classes.
extension XCTestCase {
    /// The one empty cell `-prefill 1` leaves.
    func emptyCell(_ app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(
            format: "label BEGINSWITH 'Row ' AND (label ENDSWITH 'empty' OR label CONTAINS 'notes')")).firstMatch
    }

    /// Fills the last empty cell by trying digits until the puzzle is solved (with `-leaveOnes`, 1 does it).
    func solveLastCell(_ app: XCUIApplication) {
        let cell = emptyCell(app)
        XCTAssertTrue(cell.waitForExistence(timeout: 15))
        // Its label changes as digits go in, so find it again by position ("Row r, column c,").
        let position = cell.label.components(separatedBy: ", ").prefix(2).joined(separator: ", ") + ","
        let target = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", position)).firstMatch
        for d in 1...9 {
            let key = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "\(d),")).firstMatch
            // Select it, however many taps that takes (an open hint can take the first one).
            for _ in 0..<3 where !target.isSelected { target.tap() }
            key.tap()
            if app.staticTexts["Solved!"].waitForExistence(timeout: 2) || app.staticTexts["Chapter complete!"].exists { return }
            // Typo protection keeps digits from replacing each other: take the wrong one back first
            // (only while it's still there, so a slow completion card never gets these taps).
            guard target.label.hasPrefix(position + " \(d)") else { continue }
            for _ in 0..<3 where !target.isSelected { target.tap() }
            key.tap()
        }
        XCTFail("no digit solved the puzzle")
    }

    func continueSubtitle(_ app: XCUIApplication) -> String {
        let button = app.buttons["continue"]
        XCTAssertTrue(button.waitForExistence(timeout: 10))
        return button.label
    }
}
