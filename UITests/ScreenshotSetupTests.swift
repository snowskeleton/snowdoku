import XCTest

/// Not a test of the app: prepares a simulator for `Design/screenshots/capture.sh`. Skipped unless the script asks
/// for it (`TEST_RUNNER_SNOWDOKU_SCREENSHOT_SETUP=1`), so the suite never touches the Settings app.
@MainActor
final class ScreenshotSetupTests: XCTestCase {
    /// iPadOS opens apps in resizable windows by default, which puts the app's name in the status bar and resize
    /// handles in the corners. App Store screenshots want Full Screen Apps (Settings → Multitasking & Gestures).
    /// No defaults key holds this choice, so it's picked in the Settings app.
    func testFullScreenApps() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["SNOWDOKU_SCREENSHOT_SETUP"] != nil,
                          "only run by Design/screenshots/capture.sh")
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad, "iPad only")
        let settings = XCUIApplication(bundleIdentifier: "com.apple.Preferences")
        settings.terminate()
        settings.launch()
        let page = settings.buttons["com.apple.settings.multitaskingAndGestures"].firstMatch
        XCTAssertTrue(page.waitForExistence(timeout: 10), "Settings has Multitasking & Gestures")
        page.tap()
        let full = settings.buttons["com.apple.settings.multitaskingAndGestures.fullScreenApps"].firstMatch
        XCTAssertTrue(full.waitForExistence(timeout: 5), "Multitasking & Gestures offers Full Screen Apps")
        full.tap()
        let picked = expectation(for: NSPredicate(format: "isSelected == true"), evaluatedWith: full)
        wait(for: [picked], timeout: 5)
        settings.terminate()
    }
}
