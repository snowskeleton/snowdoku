import XCTest

/// The campaign: everything is open, lessons stay in the campaign, a level counts only without hints, and Continue picks up
/// where the player left off (campaign or free play).
final class CampaignTests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    /// The one empty cell `-prefill 1` leaves.
    func emptyCell(_ app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(
            format: "label BEGINSWITH 'Row ' AND (label ENDSWITH 'empty' OR label CONTAINS 'notes')")).firstMatch
    }

    /// Fills the last empty cell by trying digits until the puzzle is solved.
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

    /// Every chapter and step is open from the start; the chapter points at its next step.
    func testEverythingIsOpen() {
        let app = XCUIApplication()
        app.launchArguments = ["-padLayout", "twoPads", "-resetGames", "-resetCampaign"]
        app.launch()
        XCTAssertTrue(app.staticTexts["Campaign"].waitForExistence(timeout: 10))
        app.staticTexts["Campaign"].tap()
        let first = app.buttons.matching(NSPredicate(format: "label BEGINSWITH '1. Full House'")).firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: 5))
        first.tap()
        XCTAssertTrue(app.navigationBars["Full House"].waitForExistence(timeout: 5))
        let firstSteps = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'First Steps'")).firstMatch
        XCTAssertTrue(firstSteps.label.contains("Up next"), firstSteps.label)
        for step in ["First Steps", "Less Help", "Spotlight 1", "Drills", "Boss", "Endless"] {
            let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", step)).firstMatch
            app.scroll(to: row)
            XCTAssertTrue(row.isEnabled, "\(step) is open")
        }
        app.navigationBars["Full House"].buttons.firstMatch.tap()
        let late = app.buttons.matching(NSPredicate(format: "label BEGINSWITH '20. '")).firstMatch
        app.scroll(to: late)
        XCTAssertTrue(late.isEnabled, "a chapter far down the path is open before anything is played")
    }

    /// The chapter's lesson opens inside the campaign, has pictures and no way out to the
    /// technique page, and its Play button starts the chapter's next step.
    func testLessonStaysInTheCampaign() {
        let app = XCUIApplication()
        app.launchArguments = ["-padLayout", "twoPads", "-resetGames", "-resetCampaign", "-campaignPath", "fullHouse"]
        app.launch()
        let lesson = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Lesson'")).firstMatch
        XCTAssertTrue(lesson.waitForExistence(timeout: 10))
        lesson.tap()
        XCTAssertTrue(app.staticTexts["Rows, columns and boxes"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Learn it step by step"].exists)
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label CONTAINS 'Drill: find'")).firstMatch.exists,
                       "the lesson doesn't offer the technique page's practice buttons")
        let play = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Play: First Steps'")).firstMatch
        app.scroll(to: play)
        play.tap()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Row '")).firstMatch.waitForExistence(timeout: 15))
        // The back button is named after the screen it returns to: the chapter, not the lesson.
        let back = app.navigationBars.buttons["Full House"]
        XCTAssertTrue(back.waitForExistence(timeout: 5), "leaving the board goes back to the chapter")
        back.tap()
        XCTAssertTrue(app.navigationBars["Full House"].waitForExistence(timeout: 5))
    }

    /// A technique page sends the player to its campaign lesson, without a Play button.
    func testTechniquePageLinksToTheLesson() {
        let app = XCUIApplication()
        app.launchArguments = ["-padLayout", "twoPads", "-technique", "hiddenSingleBox"]
        app.launch()
        let learn = app.buttons["Learn it step by step"]
        XCTAssertTrue(learn.waitForExistence(timeout: 10))
        learn.tap()
        XCTAssertTrue(app.staticTexts["Follow one digit"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Play:'")).firstMatch.exists)
    }

    func testSolvingWithoutHintsOpensTheNextStep() {
        let app = XCUIApplication()
        app.launchArguments = ["-padLayout", "twoPads", "-resetGames", "-campaignDone", "4", "-campaign", "pointing", "spotlight0", "-prefill", "1"]
        app.launch()
        solveLastCell(app)
        XCTAssertTrue(app.buttons["Next level"].exists)
        app.buttons["Back"].tap()
        XCTAssertTrue(continueSubtitle(app).contains("Pointing · Spotlight 2"), continueSubtitle(app))
    }

    func testAHintedSolveAsksForAnother() {
        let app = XCUIApplication()
        app.launchArguments = ["-padLayout", "twoPads", "-resetGames", "-campaignDone", "4", "-campaign", "pointing", "spotlight0", "-prefill", "1"]
        app.launch()
        XCTAssertTrue(app.buttons["Hint"].waitForExistence(timeout: 15))
        app.buttons["Hint"].tap()
        solveLastCell(app)
        XCTAssertTrue(app.buttons["Try another"].exists)
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS 'without hints'")).firstMatch.exists)
        app.buttons["Back"].tap()
        XCTAssertTrue(continueSubtitle(app).contains("Pointing · Spotlight 1"), continueSubtitle(app))
    }

    func testBeatingTheBossOpensTheNextChapter() {
        let app = XCUIApplication()
        app.launchArguments = ["-padLayout", "twoPads", "-resetGames", "-campaignDone", "4", "-campaign", "pointing", "boss", "-prefill", "1"]
        app.launch()
        solveLastCell(app)
        XCTAssertTrue(app.staticTexts["Chapter complete!"].exists)
        XCTAssertTrue(app.buttons["Next chapter"].exists)
        app.buttons["Back"].tap()
        XCTAssertTrue(continueSubtitle(app).contains("Claiming"), continueSubtitle(app))
    }

    func testContinueAfterFreePlayStartsAnotherOfThatLevel() throws {
        let app = XCUIApplication()
        // A Beginner puzzle from the bank.
        app.launchArguments = ["-padLayout", "twoPads", "-resetGames", "-puzzle",
                               "...35.2.......8.315.......7..8..4..2.5..8.14.1...9..8......2...69......48....697.", "-prefill", "1"]
        app.launch()
        solveLastCell(app)
        app.buttons["Home"].tap()
        let subtitle = continueSubtitle(app).replacingOccurrences(of: "Continue, ", with: "")
        // "Beginner 2 · new game": another game of the level just played.
        let level = try XCTUnwrap(subtitle.components(separatedBy: " · ").first)
        XCTAssertTrue(level.hasPrefix("Beginner ") && subtitle.hasSuffix(" · new game"), subtitle)
        app.buttons["continue"].tap()
        XCTAssertTrue(app.navigationBars[level].waitForExistence(timeout: 10))
    }

    func testFreePlayListsTheTiers() {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.staticTexts["Free Play"].waitForExistence(timeout: 10))
        app.staticTexts["Free Play"].tap()
        XCTAssertTrue(app.navigationBars["Free Play"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Beginner,'")).firstMatch.exists)
    }
}
