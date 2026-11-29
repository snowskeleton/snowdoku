import XCTest

/// New games come from the bundled puzzle bank, so they open at once, Impossible included.
final class PuzzleBankTests: XCTestCase {
    func testImpossibleIsOfferedAndStartsFromTheBank() {
        continueAfterFailure = false
        let app = XCUIApplication.forTesting()
        app.launch()
        XCTAssertTrue(app.staticTexts["Free Play"].waitForExistence(timeout: 10))
        app.staticTexts["Free Play"].tap()

        let impossible = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Impossible")).firstMatch
        app.scroll(to: impossible).tap()

        // On-device generation can't make Impossible at all, so a board here means the bank served it.
        let cell = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH %@", "Row 1, column 1,")).firstMatch
        XCTAssertTrue(cell.waitForExistence(timeout: 5), "an Impossible game should open on the board")
    }
}
