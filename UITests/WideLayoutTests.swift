import XCTest

/// In wide space the board sits beside the control panel, which keeps its own bar above the keys
/// (not the toolbar), as in tall space.
final class WideLayoutTests: XCTestCase {
    override func tearDown() {
        XCUIDevice.shared.orientation = .portrait
    }

    func testControlsStayAbovePadsWhenWide() throws {
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad, "iPhone is portrait-only")
        XCUIDevice.shared.orientation = .landscapeLeft
        let app = XCUIApplication.forTesting()
        app.launchArguments = ["-padLayout", "twoPads", "-puzzle", BoardInputTests.puzzle]
        app.launch()

        let hint = app.buttons["Hint"]
        XCTAssertTrue(hint.waitForExistence(timeout: 10))
        XCTAssertFalse(app.navigationBars.buttons["Hint"].exists, "controls are not in the toolbar")
        let pad = app.buttons.matching(NSPredicate(format: "label BEGINSWITH '1,'")).firstMatch
        XCTAssertLessThan(app.buttons["Game menu"].firstMatch.frame.maxY, pad.frame.minY, "the bar sits above the keys")
        XCTAssertGreaterThan(hint.frame.maxY, pad.frame.minY, "Hint is a key beside the digits")
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "wide"; shot.lifetime = .keepAlways
        add(shot)
    }
}
