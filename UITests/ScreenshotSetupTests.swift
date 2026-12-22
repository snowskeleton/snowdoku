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

    /// The iPhone Duo boots folded, showing only its cover screen. The listing shows the main screen, so the hinge
    /// is opened flat. Only a UI test can move the hinge (no simctl command does), and a reboot folds it again,
    /// so the script runs this after every boot. The main screen shows in landscape unless
    /// `SNOWDOKU_SCREENSHOT_ORIENTATION=portrait`.
    func testUnfold() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["SNOWDOKU_SCREENSHOT_SETUP"] != nil,
                          "only run by Design/screenshots/capture.sh")
        guard let hinge = XCUIDevice.shared.hinge else { throw XCTSkip("only on a device with a hinge") }
        hinge.angle = .pi
        for _ in 0..<20 where hinge.angle < .pi * 0.95 { Thread.sleep(forTimeInterval: 0.5) }
        XCTAssertGreaterThan(hinge.angle, .pi * 0.95, "the hinge opened")
        Thread.sleep(forTimeInterval: 2)   // SpringBoard moves to the main screen
        // The main screen is mounted sideways: held upright, the device shows it in landscape, and turned on
        // its side, in portrait.
        let orientation = ProcessInfo.processInfo.environment["SNOWDOKU_SCREENSHOT_ORIENTATION"]
        XCUIDevice.shared.orientation = orientation == "portrait" ? .landscapeLeft : .portrait
        Thread.sleep(forTimeInterval: 1)
    }
}
