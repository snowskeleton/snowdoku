import XCTest

/// The hint panel floats at the bottom of the screen, over the pads, and never moves the board.
final class HintPanelTests: XCTestCase {
    override func setUp() { continueAfterFailure = false }
    override func tearDown() { XCUIDevice.shared.orientation = .portrait }

    func launch(_ extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication.forTesting()
        app.launchArguments = ["-puzzle", BoardInputTests.puzzle] + (extra.contains("-padLayout") ? [] : ["-padLayout", "twoPads"]) + (extra.contains("-noteNotation") ? [] : ["-noteNotation", "manual"]) + extra
        app.launch()
        XCTAssertTrue(app.buttons["Hint"].firstMatch.waitForExistence(timeout: 10))
        return app
    }

    /// Opens the hint and checks the panel sits at the bottom of the screen, below the top of the
    /// pads, as it grows, and that the board stays where it was.
    func assertAnchoredAtBottom(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let board = cell(app, 5, 5)
        XCTAssertTrue(board.waitForExistence(timeout: 10), file: file, line: line)
        let boardFrame = board.frame
        let firstKey = app.buttons.matching(NSPredicate(format: "label BEGINSWITH '1,'")).firstMatch
        app.buttons["Hint"].firstMatch.tap()
        let more = app.buttons["Show more"]
        XCTAssertTrue(more.waitForExistence(timeout: 5), "hint panel is open", file: file, line: line)
        for reveal in 0..<3 {
            if reveal > 0 { more.tap() }
            let window = app.windows.firstMatch.frame
            XCTAssertGreaterThan(more.frame.maxY, window.maxY - 120, "the panel sits at the bottom of the screen", file: file, line: line)
            XCTAssertGreaterThan(more.frame.minY, firstKey.frame.minY, "the panel's bottom row is down among the pads", file: file, line: line)
            XCTAssertEqual(board.frame, boardFrame, "the board doesn't move", file: file, line: line)
        }
    }

    func testHintPanelSitsAtTheBottomWithTwoPads() {
        assertAnchoredAtBottom(launch())
    }

    /// When the next technique applies in several places, the nudge and technique levels say how many.
    func testHintCountsInstances() {
        let app = launch()
        app.buttons["Hint"].firstMatch.tap()
        let nudge = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'There are ' AND label CONTAINS 'moves that place a digit'")).firstMatch
        XCTAssertTrue(nudge.waitForExistence(timeout: 5), "the nudge counts where the move applies")
        app.buttons["Show more"].tap()
        let technique = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Try ' AND label CONTAINS 'There are '")).firstMatch
        XCTAssertTrue(technique.waitForExistence(timeout: 5), "the technique level counts its instances")
    }

    func testHintPanelSitsAtTheBottomWithOnePad() {
        assertAnchoredAtBottom(launch(["-padLayout", "onePad"]))
    }

    func testHintPanelSitsAtTheBottomWhenWide() throws {
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad, "iPhone is portrait-only")
        XCUIDevice.shared.orientation = .landscapeLeft
        assertAnchoredAtBottom(launch())
    }

    /// Closing and reopening a hint brings it back where the player left off, and rereading it on an
    /// unchanged board isn't counted as another hint.
    func testReopeningAHintResumesItWithoutCounting() {
        let app = launch(["-prefill", "1"])
        let text = app.staticTexts["hintText"]
        app.buttons["Hint"].firstMatch.tap()
        XCTAssertTrue(text.waitForExistence(timeout: 5))
        app.buttons["Show more"].tap()
        let shown = text.label
        for _ in 0..<2 {
            app.buttons["Close hint"].tap()
            XCTAssertTrue(text.waitForNonExistence(timeout: 5))
            app.buttons["Hint"].firstMatch.tap()
            XCTAssertTrue(text.waitForExistence(timeout: 5))
            XCTAssertEqual(text.label, shown, "the reopened hint is at the level the player reached")
        }
        while app.buttons["Show more"].exists { app.buttons["Show more"].tap() }
        app.buttons["Apply"].tap()
        XCTAssertTrue(app.staticTexts["Solved!"].waitForExistence(timeout: 5))
        let summary = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH '1 hint'")).firstMatch
        XCTAssertTrue(summary.exists, "three openings of one hint count once")
    }

    func cell(_ app: XCUIApplication, _ r: Int, _ c: Int) -> XCUIElement {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH %@", "Row \(r), column \(c),")).firstMatch
    }

    func text(_ app: XCUIApplication, containing s: String) -> XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", s)).firstMatch
    }

    /// With full notes, notes the player hasn't finished (r1c3's answer, 4, never noted) aren't "removed": the hint
    /// says notes are missing, narrows to the box, then the cell, then adds what the box lacks.
    func testUnfinishedNotesAreNotCalledRemoved() {
        let app = launch(["-noteNotation", "manual", "-solvingMethod", "fullNotes"])
        XCTAssertTrue(cell(app, 1, 3).waitForExistence(timeout: 10))
        cell(app, 1, 3).tap()
        app.buttons["Note 1"].tap()
        XCTAssertEqual(cell(app, 1, 3).label, "Row 1, column 3, notes 1")
        app.buttons["Hint"].firstMatch.tap()
        XCTAssertTrue(text(app, containing: "missing notes they need").waitForExistence(timeout: 5), "the hint says notes are unfinished")
        XCTAssertFalse(text(app, containing: "you need is missing: ").exists)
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
        // Removing the 4 leaves one note, which Smart Entry would enter.
        let app = launch(["-noteNotation", "manual", "-smartEntry", "NO", "-solvingMethod", "fullNotes"])
        XCTAssertTrue(cell(app, 1, 3).waitForExistence(timeout: 10))
        cell(app, 1, 3).tap()
        app.buttons["Note 1"].tap()
        app.buttons["Note 4"].tap()
        app.buttons["Note 4"].tap()
        XCTAssertEqual(cell(app, 1, 3).label, "Row 1, column 3, notes 1")
        app.buttons["Hint"].firstMatch.tap()
        XCTAssertTrue(text(app, containing: "you need is missing: ").waitForExistence(timeout: 5))
        app.buttons["Restore notes"].tap()
        XCTAssertEqual(cell(app, 1, 3).label, "Row 1, column 3, notes 1 4")
    }
}
