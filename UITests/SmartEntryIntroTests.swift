import XCTest

/// The first-launch Smart Entry introduction: shown once, the practice row works, and the
/// Customize button opens its settings page.
final class SmartEntryIntroTests: XCTestCase {
    var app: XCUIApplication!

    override func setUp() { continueAfterFailure = false }

    func cell(_ n: Int) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", "Practice cell \(n),")).firstMatch
    }

    func label(_ n: Int) -> String { cell(n).label }

    func snapshot(_ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testPracticeThenCustomize() {
        app = XCUIApplication.forTesting()
        // The real defaults: the test pads pin Smart Entry off in the argument domain, where its
        // toggle can't change it.
        app.launchEnvironment["SNOWDOKU_CLASSIC_PADS"] = nil
        app.launchArguments = ["-smartEntryIntro"]
        app.launch()
        XCTAssertTrue(app.navigationBars["Meet Smart Entry"].waitForExistence(timeout: 10))

        // Try 1: the 4 is armed. Tap the 4s out of cells 2, 4 and 9; cell 7's is the last.
        app.scroll(to: app.buttons["Start Over"])
        app.swipeUp()
        for n in [2, 4, 9] { cell(n).tap() }
        XCTAssertEqual(label(2), "Practice cell 2, notes 3 6")
        XCTAssertFalse(app.staticTexts["That's it!"].exists)
        snapshot("try 1 before the last tap")
        cell(7).tap()
        XCTAssertEqual(label(7), "Practice cell 7, 4")
        XCTAssertTrue(app.staticTexts["That's it!"].exists)
        snapshot("try 1 done")
        app.buttons["Next"].tap()

        // Try 2: the middle cell is selected. Remove 2 and 8 on the pad, then tap 5.
        app.buttons["2, notes"].tap()
        app.buttons["8, notes"].tap()
        XCTAssertEqual(label(5), "Practice cell 5, notes 5")
        app.buttons["5, notes"].tap()
        XCTAssertEqual(label(5), "Practice cell 5, 5")
        XCTAssertTrue(app.staticTexts["That's it!"].exists)
        snapshot("try 2 done")
        app.buttons["Next"].tap()

        // Try 3: the 8 is armed. A tap on cell 2 only takes its note out; a hold enters it.
        cell(2).tap()
        XCTAssertEqual(label(2), "Practice cell 2, notes 3")
        XCTAssertFalse(app.staticTexts["That's it!"].exists)
        cell(2).press(forDuration: 0.8)
        XCTAssertEqual(label(2), "Practice cell 2, 8")
        XCTAssertTrue(app.staticTexts["That's it!"].exists)
        XCTAssertTrue(app.buttons["Try Again"].exists, "three tries")
        snapshot("try 3 done")

        // Customize closes the introduction and opens Settings → Entry, where the number pad is picked.
        app.scroll(to: app.buttons["Customize"])
        snapshot("bottom")
        app.buttons["Customize"].tap()
        XCTAssertTrue(app.navigationBars["Meet Smart Entry"].waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.navigationBars["Entry"].waitForExistence(timeout: 5), "lands on the Entry page")
        snapshot("customize")
        // Pick another pad, then Smart Entry again, and leave it on.
        app.buttons["Two pads"].tap()
        XCTAssertTrue(app.buttons["Two pads"].isSelected)
        XCTAssertFalse(app.buttons["Smart Entry"].isSelected)
        app.buttons["Smart Entry"].tap()
        XCTAssertTrue(app.buttons["Smart Entry"].isSelected)
        app.buttons["Smart Entry options"].tap()
        XCTAssertTrue(app.navigationBars["Smart Entry"].waitForExistence(timeout: 5), "its options page is a tap away")
    }

    func testShownOnlyUntilSeen() {
        app = XCUIApplication.forTesting()
        app.launchEnvironment["SNOWDOKU_SKIP_INTRO"] = nil
        app.launchArguments = ["-smartEntryIntroSeen", "NO"]
        app.launch()
        XCTAssertTrue(app.navigationBars["Meet Smart Entry"].waitForExistence(timeout: 10), "a first launch shows it")
        app.terminate()
        app.launchArguments = ["-smartEntryIntroSeen", "YES"]
        app.launch()
        XCTAssertTrue(app.tab("Play").waitForExistence(timeout: 10))
        XCTAssertFalse(app.navigationBars["Meet Smart Entry"].exists, "seen: not shown again")
    }

    func testDoneClosesIt() {
        app = XCUIApplication.forTesting()
        app.launchArguments = ["-smartEntryIntro"]
        app.launch()
        XCTAssertTrue(app.navigationBars["Meet Smart Entry"].waitForExistence(timeout: 10))
        app.navigationBars["Meet Smart Entry"].buttons["Done"].tap()
        XCTAssertTrue(app.navigationBars["Meet Smart Entry"].waitForNonExistence(timeout: 5))
    }
}
