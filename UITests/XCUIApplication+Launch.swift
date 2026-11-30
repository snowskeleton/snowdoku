import XCTest

extension XCUIApplication {
    /// The app as every UI test launches it: with animations off and no first-launch introduction, so taps don't wait for
    /// transitions to settle. The flag rides in the environment, so tests can still assign
    /// `launchArguments` wholesale.
    static func forTesting() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["SNOWDOKU_NO_ANIMATIONS"] = "1"
        // The first-launch Smart Entry introduction would cover every test's first screen.
        app.launchEnvironment["SNOWDOKU_SKIP_INTRO"] = "1"
        return app
    }
}
