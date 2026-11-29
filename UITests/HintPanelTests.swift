import XCTest

/// The hint panel floats over the controls row (and the board above it), never over the pads.
final class HintPanelTests: XCTestCase {
    override func setUp() { continueAfterFailure = false }
    override func tearDown() { XCUIDevice.shared.orientation = .portrait }

    func launch(_ extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-puzzle", BoardInputTests.puzzle] + (extra.contains("-padLayout") ? [] : ["-padLayout", "twoPads"]) + extra
        app.launch()
        XCTAssertTrue(app.buttons["Hint"].firstMatch.waitForExistence(timeout: 10))
        return app
    }

    func assertPadsUncovered(_ app: XCUIApplication, notes: Bool, file: StaticString = #filePath, line: UInt = #line) {
        let more = app.buttons["Show more"]
        XCTAssertTrue(more.waitForExistence(timeout: 5), "hint panel is open", file: file, line: line)
        for d in 1...9 {
            let big = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "\(d),")).firstMatch
            XCTAssertTrue(big.isHittable, "digit \(d) stays tappable under the hint panel", file: file, line: line)
            XCTAssertFalse(big.frame.intersects(more.frame), "Show more doesn't sit on digit \(d)", file: file, line: line)
            if notes {
                XCTAssertTrue(app.buttons["Note \(d)"].isHittable, "note \(d) stays tappable", file: file, line: line)
            }
        }
    }

    func testHintPanelLeavesTwoPadsTappable() {
        let app = launch()
        app.buttons["Hint"].firstMatch.tap()
        assertPadsUncovered(app, notes: true)
        // Grows upward as the hint gets longer, still clear of the pads.
        app.buttons["Show more"].tap()
        app.buttons["Show more"].tap()
        assertPadsUncovered(app, notes: true)
    }

    /// When the next technique applies in several places, the nudge and technique levels say how many.
    func testHintCountsInstances() {
        let app = launch()
        app.buttons["Hint"].firstMatch.tap()
        let nudge = app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'places a digit in' AND label CONTAINS 'places. Can you find one?'")).firstMatch
        XCTAssertTrue(nudge.waitForExistence(timeout: 5), "the nudge counts where the move applies")
        app.buttons["Show more"].tap()
        let technique = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Try a' AND label CONTAINS 'on the board'")).firstMatch
        XCTAssertTrue(technique.waitForExistence(timeout: 5), "the technique level counts its instances")
    }

    func testHintPanelLeavesOnePadTappable() {
        let app = launch(["-padLayout", "onePad"])
        app.buttons["Hint"].firstMatch.tap()
        assertPadsUncovered(app, notes: false)
        XCTAssertTrue(app.buttons["Undo"].isHittable, "the one pad's own keys stay tappable")
    }

    func testHintPanelLeavesPadsTappableWhenWide() throws {
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad, "iPhone is portrait-only")
        XCUIDevice.shared.orientation = .landscapeLeft
        let app = launch()
        app.buttons["Hint"].firstMatch.tap()
        assertPadsUncovered(app, notes: true)
    }

    func cell(_ app: XCUIApplication, _ r: Int, _ c: Int) -> XCUIElement {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH %@", "Row \(r), column \(c),")).firstMatch
    }

    func text(_ app: XCUIApplication, containing s: String) -> XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", s)).firstMatch
    }

    /// Notes the player hasn't finished (r1c3's answer, 4, never noted) aren't "removed": the hint
    /// says notes are missing, narrows to the box, then the cell, then adds what the box lacks.
    func testUnfinishedNotesAreNotCalledRemoved() {
        let app = launch()
        XCTAssertTrue(cell(app, 1, 3).waitForExistence(timeout: 10))
        cell(app, 1, 3).tap()
        app.buttons["Note 1"].tap()
        XCTAssertEqual(cell(app, 1, 3).label, "Row 1, column 3, notes 1")
        app.buttons["Hint"].firstMatch.tap()
        XCTAssertTrue(text(app, containing: "missing notes they need").waitForExistence(timeout: 5), "the hint says notes are unfinished")
        XCTAssertFalse(text(app, containing: "removed the real answer").exists)
        app.buttons["Show more"].tap()
        XCTAssertTrue(text(app, containing: "Look at box 1.").waitForExistence(timeout: 5))
        app.buttons["Show more"].tap()
        XCTAssertTrue(text(app, containing: "Look at r1c3.").waitForExistence(timeout: 5))
        app.buttons["Show more"].tap()
        XCTAssertTrue(text(app, containing: "Box 1 is missing notes: r1c3 needs 2 and 4.").waitForExistence(timeout: 5))
        app.buttons["Add notes"].tap()
        XCTAssertEqual(cell(app, 1, 3).label, "Row 1, column 3, notes 1 2 4")
    }

    /// A noted answer the player then removed still gets "Restore notes".
    func testRemovedAnswerStillGetsRestore() {
        let app = launch()
        XCTAssertTrue(cell(app, 1, 3).waitForExistence(timeout: 10))
        cell(app, 1, 3).tap()
        app.buttons["Note 1"].tap()
        app.buttons["Note 4"].tap()
        app.buttons["Note 4"].tap()
        XCTAssertEqual(cell(app, 1, 3).label, "Row 1, column 3, notes 1")
        app.buttons["Hint"].firstMatch.tap()
        XCTAssertTrue(text(app, containing: "removed the real answer").waitForExistence(timeout: 5))
        app.buttons["Restore notes"].tap()
        XCTAssertEqual(cell(app, 1, 3).label, "Row 1, column 3, notes 1 4")
    }
}
