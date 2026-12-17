import XCTest

/// Settings: the Play style preset on the main page, and a page per category.
final class SettingsTests: XCTestCase {
    var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication.forTesting()
        app.launchEnvironment["SNOWDOKU_CLASSIC_PADS"] = nil   // the real defaults
        app.launch()
        XCTAssertTrue(app.tab("Settings").waitForExistence(timeout: 10))
        app.tab("Settings").tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
    }

    func open(_ page: String) {
        app.scroll(to: app.buttons[page]).tap()
        XCTAssertTrue(app.navigationBars[page].waitForExistence(timeout: 5))
    }

    func back() {
        app.navigationBars.buttons["BackButton"].tap()
    }

    func testEachCategoryHasItsPage() {
        XCTAssertFalse(app.switches["Disable overwriting"].exists, "nothing but the preset and timer on the main page")
        open("Entry")
        XCTAssertTrue(app.buttons["Smart Entry, On"].exists, "on by default")
        XCTAssertTrue(app.buttons["Note style"].exists || app.staticTexts["Note style"].exists)
        XCTAssertTrue(app.buttons["Solving method"].exists || app.staticTexts["Solving method"].exists)
        XCTAssertTrue(app.scroll(to: app.switches["Remove notes when placing a digit"]).exists)
        XCTAssertTrue(app.scroll(to: app.switches["Skip notes that break a rule"]).exists, "under Drag to add notes, which is on")
        app.switches["Drag to add notes"].switches.firstMatch.tap()
        XCTAssertFalse(app.switches["Skip notes that break a rule"].exists, "only matters for drags")
        app.switches["Drag to add notes"].switches.firstMatch.tap()
        XCTAssertEqual(app.scroll(to: app.switches["Catch near misses"]).value as? String, "1", "on by default")
        XCTAssertTrue(app.scroll(to: app.switches["Disable overwriting"]).exists)
        XCTAssertTrue(app.switches["Undo on re-entry"].exists)
        back()
        open("Highlighting")
        XCTAssertTrue(app.switches["Notes with that digit"].exists)
        back()
        open("Mistakes")
        XCTAssertTrue(app.switches["Delay mistakes"].exists)
        XCTAssertTrue(app.switches["Include notes"].exists)
        back()
        open("Auto-complete")
        XCTAssertTrue(app.switches["Offer to finish obvious endgames"].exists)
    }

    func testAPresetSetsTheTogglesAndAChangeMakesItCustom() {
        XCTAssertTrue(app.buttons["Play style, Smart"].exists || app.buttons["Play style"].exists)
        pick("Classic")
        open("Entry")
        XCTAssertTrue(app.buttons["Smart Entry, Off"].exists, "Classic turns Smart Entry off")
        back()
        open("Highlighting")
        app.switches["Notes with that digit"].switches.firstMatch.tap()
        back()
        XCTAssertTrue(app.staticTexts["Custom"].waitForExistence(timeout: 5) || app.buttons["Play style, Custom"].exists)
        pick("Smart")
        open("Entry")
        XCTAssertTrue(app.buttons["Smart Entry, On"].exists)
        back()
        open("Highlighting")
        XCTAssertEqual(app.switches["Notes with that digit"].value as? String, "1", "Smart puts it back")
    }

    /// Chooses a play style from the menu picker.
    func pick(_ style: String) {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Play style'")).firstMatch.tap()
        XCTAssertTrue(app.buttons[style].waitForExistence(timeout: 5))
        app.buttons[style].tap()
    }
}
