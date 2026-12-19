import XCTest

/// Playing campaign levels: a tutorial counts its puzzles as their moves are found, the boss counts
/// only without hints and finishes the chapter, and Continue picks up where the player left off. Split from `CampaignTests` so parallel runs balance.
final class CampaignSolveTests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    /// The first tutorial puzzle is guided: the move is drawn and its digit armed. Finding it
    /// counts one of four, and the next puzzle only picks out the digit.
    func testTutorialCountsItsPuzzles() {
        let app = XCUIApplication.forTesting()
        app.launchArguments = ["-padLayout", "twoPads", "-resetGames", "-resetCampaign", "-campaignDone", "5", "-campaign", "pointing", "tutorial0", "-hint", "4"]
        app.launch()
        XCTAssertTrue(app.staticTexts["Follow the Pointing"].waitForExistence(timeout: 15))
        XCTAssertTrue(app.buttons["Apply"].waitForExistence(timeout: 10))
        app.buttons["Apply"].tap()
        XCTAssertTrue(app.staticTexts["That's the Pointing!"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["1 of 4."].exists)
        app.buttons["Next puzzle"].tap()
        XCTAssertTrue(app.staticTexts["Find the Pointing"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.staticTexts["That's the Pointing!"].exists, "Next puzzle left the found one up")
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(continueSubtitle(app).contains("Pointing · Tutorial"), continueSubtitle(app))
    }

    func testAHintedSolveAsksForAnother() {
        let app = XCUIApplication.forTesting()
        app.launchArguments = ["-padLayout", "twoPads", "-resetGames", "-campaignDone", "5", "-campaign", "pointing", "boss", "-prefill", "1", "-leaveOnes"]
        app.launch()
        XCTAssertTrue(app.buttons["Hint"].waitForExistence(timeout: 15))
        app.buttons["Hint"].tap()
        // The panel floats over the pads, and the last cell's answer may not be 1 (a spotlight
        // can start with every 1 placed): close it so every key can be reached.
        XCTAssertTrue(app.buttons["Close hint"].waitForExistence(timeout: 5))
        app.buttons["Close hint"].tap()
        solveLastCell(app)
        XCTAssertTrue(app.buttons["Try another"].exists)
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS 'No hints to move on'")).firstMatch.exists)
        cardBack(app).tap()
        // The boss isn't done, and the chapter's tutorial comes first.
        XCTAssertTrue(continueSubtitle(app).contains("Pointing · Tutorial"), continueSubtitle(app))
    }

    func testBeatingTheBossOpensTheNextChapter() {
        let app = XCUIApplication.forTesting()
        app.launchArguments = ["-padLayout", "twoPads", "-resetGames", "-campaignDone", "5", "-campaign", "pointing", "boss", "-prefill", "1", "-leaveOnes"]
        app.launch()
        solveLastCell(app)
        XCTAssertTrue(app.staticTexts["Chapter complete!"].exists)
        XCTAssertTrue(app.buttons["Next chapter"].exists)
        cardBack(app).tap()
        XCTAssertTrue(continueSubtitle(app).contains("Claiming"), continueSubtitle(app))
    }

    /// The chapter-complete card counts the chapter's technique in plain words: it once showed
    /// Foundation's grammar markup raw ("^[1 time](inflect: true)").
    func testBossCardCountsUsesInPlainWords() {
        let app = XCUIApplication.forTesting()
        app.launchArguments = ["-padLayout", "twoPads", "-resetGames", "-campaign", "fullHouse", "boss", "-prefill", "1", "-leaveOnes"]
        app.launch()
        solveLastCell(app)
        XCTAssertTrue(app.staticTexts["Chapter complete!"].exists)
        let note = app.staticTexts.containing(NSPredicate(format: "label BEGINSWITH 'You used Full House'")).firstMatch
        XCTAssertTrue(note.exists)
        XCTAssertTrue(note.label.hasPrefix("You used Full House 1 time."), note.label)
        XCTAssertFalse(note.label.contains("^["), note.label)
        XCTAssertFalse(app.staticTexts.containing(NSPredicate(format: "label CONTAINS '^['")).firstMatch.exists)
    }

    func testContinueAfterFreePlayStartsAnotherOfThatLevel() throws {
        let app = XCUIApplication.forTesting()
        // A Beginner puzzle from the bank.
        app.launchArguments = ["-padLayout", "twoPads", "-resetGames", "-puzzle",
                               "...35.2.......8.315.......7..8..4..2.5..8.14.1...9..8......2...69......48....697.", "-prefill", "1", "-leaveOnes"]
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

    /// The completion card's Back, not the navigation bar's (which can read Back too).
    private func cardBack(_ app: XCUIApplication) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label == 'Back' AND identifier != 'BackButton'")).firstMatch
    }
}
