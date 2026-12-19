import XCTest

/// The campaign's screens: everything is open, lessons stay in the campaign, and Free Play lists
/// the tiers. Solving levels is in `CampaignSolveTests`.
final class CampaignTests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    /// Every chapter and step is open from the start; the chapter points at its next step.
    func testEverythingIsOpen() {
        let app = XCUIApplication.forTesting()
        app.launchArguments = ["-padLayout", "twoPads", "-resetGames", "-resetCampaign"]
        app.launch()
        XCTAssertTrue(app.staticTexts["Lessons"].waitForExistence(timeout: 10))
        app.staticTexts["Lessons"].tap()
        let first = app.buttons.matching(NSPredicate(format: "label BEGINSWITH '1. Full House'")).firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: 5))
        first.tap()
        XCTAssertTrue(app.navigationBars["Full House"].waitForExistence(timeout: 5))
        let tutorial = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Tutorial'")).firstMatch
        XCTAssertTrue(tutorial.label.contains("Up next"), tutorial.label)
        for step in ["Tutorial", "Race", "Boss", "Endless"] {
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
        let app = XCUIApplication.forTesting()
        app.launchArguments = ["-padLayout", "twoPads", "-resetGames", "-resetCampaign", "-campaignPath", "fullHouse"]
        app.launch()
        // Not the back button, "Lessons".
        let lesson = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Lesson' AND NOT label BEGINSWITH 'Lessons'")).firstMatch
        XCTAssertTrue(lesson.waitForExistence(timeout: 10))
        lesson.tap()
        XCTAssertTrue(app.staticTexts["Rows, columns, and boxes"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Lesson"].exists)
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label == 'Drill'")).firstMatch.exists,
                       "the lesson doesn't offer the technique page's practice buttons")
        let play = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Play: Tutorial'")).firstMatch
        app.scroll(to: play)
        play.tap()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Row '")).firstMatch.waitForExistence(timeout: 15))
        // Back goes to the chapter, not the lesson. iOS 27.3 labels the button "Back"; 27.2 named it after the chapter.
        let back = app.navigationBars.buttons.matching(NSPredicate(format: "label == 'Full House' OR identifier == 'BackButton'")).firstMatch
        XCTAssertTrue(back.waitForExistence(timeout: 5), "\(app.navigationBars.buttons.allElementsBoundByIndex.map { $0.label })")
        back.tap()
        XCTAssertTrue(app.navigationBars["Full House"].waitForExistence(timeout: 5))
    }

    /// A technique page sends the player to its campaign lesson, without a Play button.
    func testTechniquePageLinksToTheLesson() {
        let app = XCUIApplication.forTesting()
        app.launchArguments = ["-padLayout", "twoPads", "-technique", "hiddenSingleBox"]
        app.launch()
        let learn = app.buttons["Lesson"]
        XCTAssertTrue(learn.waitForExistence(timeout: 10))
        learn.tap()
        XCTAssertTrue(app.staticTexts["Follow one digit"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Play:'")).firstMatch.exists)
    }
    func testFreePlayListsTheTiers() {
        let app = XCUIApplication.forTesting()
        app.launch()
        XCTAssertTrue(app.staticTexts["General"].waitForExistence(timeout: 10))
        app.staticTexts["General"].tap()
        XCTAssertTrue(app.navigationBars["General"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Beginner,'")).firstMatch.exists)
    }
}
