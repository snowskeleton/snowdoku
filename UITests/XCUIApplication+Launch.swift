import XCTest

extension XCUIApplication {
    /// The app as every UI test launches it: with animations off, so taps don't wait for
    /// transitions to settle. The flag rides in the environment, so tests can still assign
    /// `launchArguments` wholesale.
    static func forTesting() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["SNOWDOKU_NO_ANIMATIONS"] = "1"
        return app
    }
}
