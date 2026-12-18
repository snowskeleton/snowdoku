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

    /// A row whose label starts with `text`, whatever kind of element the picker shows as.
    func labeled(_ text: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", text)).firstMatch
    }

    func back() {
        app.navigationBars.buttons["BackButton"].tap()
    }

    func testEachCategoryHasItsPage() {
        XCTAssertFalse(app.switches["Disable overwriting"].exists, "nothing but the preset and timer on the main page")
        open("Entry")
        XCTAssertTrue(app.buttons["Smart Entry"].isSelected, "Smart Entry is the default number pad")
        XCTAssertTrue(app.buttons["Smart Entry options"].exists)
        app.buttons["Two pads"].tap()
        XCTAssertTrue(app.buttons["Two pads"].isSelected)
        XCTAssertFalse(app.buttons["Smart Entry options"].exists, "its options show only while it's picked")
        app.buttons["Smart Entry"].tap()
        XCTAssertTrue(app.buttons["Smart Entry"].isSelected)
        XCTAssertEqual(app.scroll(to: app.switches["Hint"]).value as? String, "1", "every key shows by default")
        // In page order, each scrolled to: the Number pad and Keys sections push the rest down.
        XCTAssertTrue(app.scroll(to: labeled("Solving method")).exists)
        XCTAssertTrue(app.scroll(to: labeled("Note style")).exists)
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
        // Two pads, then Smart Entry: Smart Entry keeps the player's pad for later.
        open("Entry")
        app.buttons["Two pads"].tap()
        app.buttons["Smart Entry"].tap()
        back()
        pick("Classic")
        open("Entry")
        XCTAssertFalse(app.buttons["Smart Entry"].isSelected, "Classic turns Smart Entry off")
        XCTAssertTrue(app.buttons["Two pads"].isSelected, "and lands on the player's own pad")
        back()
        open("Highlighting")
        app.switches["Notes with that digit"].switches.firstMatch.tap()
        back()
        XCTAssertTrue(app.staticTexts["Custom"].waitForExistence(timeout: 5) || app.buttons["Play style, Custom"].exists)
        pick("Smart")
        open("Entry")
        XCTAssertTrue(app.buttons["Smart Entry"].isSelected)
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
