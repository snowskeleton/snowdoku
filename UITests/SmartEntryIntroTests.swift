import XCTest

/// The first-launch Smart Entry introduction: shown once, the practice row works, and the
/// player can turn Smart Entry off from it.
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

    func testPracticeThenTurnOff() {
        app = XCUIApplication.forTesting()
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
        app.buttons["Next"].tap()

        // Try 3: the 7 is armed. Double-tap the empty middle cell.
        XCTAssertEqual(label(5), "Practice cell 5, empty")
        cell(5).tap()
        XCTAssertEqual(label(5), "Practice cell 5, notes 7")
        cell(5).tap()
        XCTAssertEqual(label(5), "Practice cell 5, 7")
        XCTAssertTrue(app.buttons["Try Again"].exists)
        snapshot("try 3 done")

        // Turn it off from the introduction, then check Settings agrees, and turn it back on.
        app.scroll(to: app.buttons["Turn Off Smart Entry"])
        snapshot("bottom")
        app.buttons["Turn Off Smart Entry"].tap()
        XCTAssertTrue(app.navigationBars["Meet Smart Entry"].waitForNonExistence(timeout: 5))
        app.tab("Settings").tap()
        app.scroll(to: app.buttons["Smart Grid"]).tap()
        app.scroll(to: app.buttons["Smart Entry, Off"]).tap()
        let toggle = app.switches["Smart Entry"]
        XCTAssertEqual(toggle.value as? String, "0")
        toggle.switches.firstMatch.tap()
        XCTAssertEqual(toggle.value as? String, "1")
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
