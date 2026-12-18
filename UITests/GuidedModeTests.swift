import XCTest

/// Guided mode from the game menu: it asks first, then the guide's card names a cell and the
/// player's tap there makes the move. The header's Guide button puts the card away and back.
final class GuidedModeTests: XCTestCase {
    var app: XCUIApplication!
    /// Easy 1 (the app tests' `GuidedGameTests.easy`): its first guided move is a single.
    static let puzzle = "....9..........392..1....7.4..8.91..8.5.......93.61..5.....8...25.3....6.4....5.."

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication.forTesting()
        app.launchArguments = ["-puzzle", Self.puzzle, "-padLayout", "onePad", "-smartEntry", "NO"]
        app.launch()
        XCTAssertTrue(cell(1, 1).waitForExistence(timeout: 10))
    }

    func cell(_ r: Int, _ c: Int) -> XCUIElement {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH %@", "Row \(r), column \(c),"))
            .firstMatch
    }

    func turnOn() {
        app.buttons["Game menu"].firstMatch.tap()
        let item = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "Guide Me")).firstMatch
        XCTAssertTrue(item.waitForExistence(timeout: 5), "the game menu offers Guide Me")
        item.tap()
        // The confirmation: a guided game stays out of the statistics.
        let confirm = app.buttons["Guide Me"].firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        confirm.tap()
    }

    var instruction: XCUIElement { app.staticTexts["guideInstruction"] }

    /// "Tap r1c8 to place 5." → (1, 8, 5)
    func target() -> (Int, Int, Int)? {
        let words = instruction.label.split(separator: " ")
        guard words.count >= 5, words[0] == "Tap", words[3] == "place" else { return nil }
        let rc = words[1].dropFirst().split(separator: "c")
        guard rc.count == 2, let r = Int(rc[0]), let c = Int(rc[1]), let d = Int(words[4].dropLast()) else { return nil }
        return (r, c, d)
    }

    func testTheGuidesTapMakesTheMove() throws {
        turnOn()
        XCTAssertTrue(instruction.waitForExistence(timeout: 5))
        let (r, c, d) = try XCTUnwrap(target(), "first move: \(instruction.label)")
        XCTAssertFalse(app.buttons["Hint"].isEnabled, "no hints while guided")
        cell(r, c).tap()
        XCTAssertEqual(cell(r, c).label, "Row \(r), column \(c), \(d)")
        XCTAssertTrue(instruction.waitForExistence(timeout: 5), "the guide moves on")
    }

    func testTheCardHidesAndComesBack() {
        turnOn()
        XCTAssertTrue(instruction.waitForExistence(timeout: 5))
        app.buttons["Hide the guide"].firstMatch.tap()
        XCTAssertFalse(instruction.waitForExistence(timeout: 1))
        XCTAssertEqual(app.buttons["guideButton"].label, "Show the guide")
        app.buttons["guideButton"].tap()
        XCTAssertTrue(instruction.waitForExistence(timeout: 5))
        app.buttons["Stop guiding"].firstMatch.tap()
        XCTAssertFalse(instruction.waitForExistence(timeout: 1))
        XCTAssertFalse(app.buttons["guideButton"].exists)
    }
}
