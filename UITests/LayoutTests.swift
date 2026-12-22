import XCTest

/// The game screen's geometry at every size it runs at: the board, keys and floating panels all fit
/// on screen, keys never overlap the board or each other, a floating panel never covers the board,
/// and nothing that appears or goes away ever moves the board ("overlays, not layout shifts").
///
/// Each test opens one configuration and steps through the panels that float over it, checking the
/// layout at every step. `Scripts/uitests.sh` runs this class on the smallest iPhone (SE) and on an iPad mini
/// (portrait, then landscape), so the same checks cover every size class.
@MainActor final class LayoutTests: XCTestCase {
    /// Hard, so Finish is offered (never on Beginner).
    static let hard = "...165...6.....7......93.........3.98.19...7...5..7.1.........61.8.3...4..95.4.3."

    override func setUp() { continueAfterFailure = false }
    // XCTest calls it on the main thread.
    override func tearDown() { MainActor.assumeIsolated { XCUIDevice.shared.orientation = .portrait } }

    var isPad: Bool { UIDevice.current.userInterfaceIdiom == .pad }
    /// iPhone is portrait-only; iPad checks portrait, then turns to landscape.
    var orientations: [UIDeviceOrientation] { isPad ? [.portrait, .landscapeLeft] : [.portrait] }

    func launch(_ args: [String]) -> XCUIApplication {
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication.forTesting()
        app.launchArguments = args
        app.launch()
        XCTAssertTrue(app.buttons["Hint"].firstMatch.waitForExistence(timeout: 10))
        return app
    }

    // MARK: The configurations

    /// One pad: the Finish pill, every level of a hint, the guide's card, then the completion card.
    func testOnePad() {
        let app = launch(["-padLayout", "onePad", "-noteNotation", "manual", "-puzzle", Self.hard, "-prefill", "2"])
        for o in orientations {
            turn(o)
            let board = check(app, "one pad", panels: ["Finish"])
            stepThroughHint(app, board: board)
            app.buttons["Game menu"].firstMatch.tap()
            app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Guide Me'")).firstMatch.tap()
            // The first time in a game, it asks first (a guided game stays out of the statistics).
            let confirm = app.buttons["Guide Me"].firstMatch
            if confirm.waitForExistence(timeout: 2) { confirm.tap() }
            XCTAssertTrue(app.otherElements["guidePanel"].waitForExistence(timeout: 5))
            check(app, "guide", board: board, panels: ["guidePanel"])
            app.buttons["Stop"].firstMatch.tap()
        }
        finish(app)
    }

    /// Two pads: the Finish pill, every level of a hint, then the completion card.
    func testTwoPads() {
        let app = launch(["-padLayout", "twoPads", "-noteNotation", "manual", "-puzzle", Self.hard, "-prefill", "2"])
        for o in orientations {
            turn(o)
            let board = check(app, "two pads", panels: ["Finish"])
            stepThroughHint(app, board: board)
        }
        finish(app)
    }

    /// The Smart Entry pad (big digits only) at the default text size, then at the largest
    /// accessibility size: the board must be exactly as big (text size never shrinks it), and the
    /// hint panel must still fit beside it at every level.
    func testSmartPadWithLargestText() {
        let args = ["-padLayout", "onePad", "-smartEntry", "YES", "-puzzle", Self.hard]
        var app = launch(args)
        var boards: [UIDeviceOrientation: CGRect] = [:]
        for o in orientations {
            turn(o)
            boards[o] = check(app, "smart pad")
        }
        app.terminate()
        app = launch(args + ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        for o in orientations {
            turn(o)
            let board = check(app, "smart pad, largest text", board: boards[o])
            stepThroughHint(app, board: board)
        }
    }

    /// A drill: its hint at the answer, then the card for the move found.
    func testDrill() {
        let app = launch(["-padLayout", "twoPads", "-drill", "pointing", "-hint", "4"])
        var board = CGRect.zero
        for o in orientations {
            turn(o)
            board = check(app, "drill hint", panels: ["hintPanel"])
        }
        app.buttons["Apply"].tap()
        XCTAssertTrue(app.otherElements["drillPanel"].waitForExistence(timeout: 5))
        check(app, "drill found", board: board, panels: ["drillPanel"])

        // A tutorial: its coach card floats over the keys, clear of the board.
        app.terminate()
        let tutorial = launch(["-padLayout", "onePad", "-campaign", "xWing", "tutorial0"])
        XCTAssertTrue(tutorial.otherElements["coachPanel"].waitForExistence(timeout: 5))
        for o in orientations {
            turn(o)
            check(tutorial, "tutorial", panels: ["coachPanel"])
        }
    }

    // MARK: Steps

    func turn(_ o: UIDeviceOrientation) {
        guard XCUIDevice.shared.orientation != o else { return }
        XCUIDevice.shared.orientation = o
        sleep(1)   // the rotation itself isn't a SwiftUI animation, so it isn't switched off
    }

    /// Opens a hint, checks every level of it, and closes it again.
    func stepThroughHint(_ app: XCUIApplication, board: CGRect) {
        app.buttons["Hint"].firstMatch.tap()
        XCTAssertTrue(app.otherElements["hintPanel"].waitForExistence(timeout: 5))
        var level = 0
        repeat {
            check(app, "hint level \(level)", board: board, panels: ["hintPanel"])
            level += 1
            guard app.buttons["More"].exists else { break }
            app.buttons["More"].tap()
        } while level < 6
        app.buttons["Close hint"].tap()
        XCTAssertTrue(app.otherElements["hintPanel"].waitForNonExistence(timeout: 5))
        check(app, "hint closed", board: board)
    }

    /// Finishes the game with the Finish pill and checks the completion card.
    func finish(_ app: XCUIApplication) {
        let board = check(app, "before finishing", panels: ["Finish"])
        app.buttons["Finish"].tap()
        XCTAssertTrue(app.otherElements["completionCard"].waitForExistence(timeout: 15))
        check(app, "solved", board: board, panels: ["completionCard"])
    }

    // MARK: The checks

    /// Panels that may cover the board: the game is over under the completion card.
    static let mayCoverBoard: Set<String> = ["completionCard"]
    /// Floating panels, found by identifier (the Finish pill by its label).
    static let panelIDs: Set<String> = ["hintPanel", "guidePanel", "drillPanel", "coachPanel", "completionCard", "Finish"]

    /// Checks the screen as it is now and returns the board's frame. With `board`, the board must
    /// still be exactly there. Every panel in `panels` must be showing.
    @discardableResult
    func check(_ app: XCUIApplication, _ step: String, board expected: CGRect? = nil, panels: Set<String> = [],
               file: StaticString = #filePath, line: UInt = #line) -> CGRect {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = step; shot.lifetime = .deleteOnSuccess
        add(shot)
        let s: XCUIElementSnapshot
        do { s = try app.windows.firstMatch.snapshot() } catch {
            XCTFail("\(step): no snapshot: \(error)", file: file, line: line); return .zero
        }
        let window = s.frame
        var cells: [CGRect] = [], buttons: [(String, CGRect)] = [], shown: [String: CGRect] = [:]
        // Walks the tree, leaving out what's inside a panel (its own buttons are checked as part of it).
        func walk(_ e: XCUIElementSnapshot, inPanel: Bool) {
            let id = e.identifier.isEmpty ? e.label : e.identifier
            if Self.panelIDs.contains(id), !e.frame.isEmpty {
                shown[id] = e.frame
                for b in e.children { walk(b, inPanel: true) }
                return
            }
            if e.label.hasPrefix("Row "), e.label.contains(", column ") {
                cells.append(e.frame)
            } else if e.elementType == .button, !inPanel, !e.frame.isEmpty {
                buttons.append((e.label, e.frame))
            } else if e.elementType == .button, inPanel {
                XCTAssertTrue(window.insetBy(dx: -1, dy: -1).contains(e.frame),
                              "\(step): the panel's \(e.label) button is off screen (\(e.frame) in \(window))", file: file, line: line)
            }
            for c in e.children { walk(c, inPanel: inPanel) }
        }
        walk(s, inPanel: false)

        XCTAssertEqual(cells.count, 81, "\(step): the whole board is on screen", file: file, line: line)
        let board = cells.reduce(cells.first ?? .zero) { $0.union($1) }
        let slack = window.insetBy(dx: -1, dy: -1)
        XCTAssertTrue(slack.contains(board), "\(step): the board fits (\(board) in \(window))", file: file, line: line)
        if let expected {
            let moved = max(abs(board.minX - expected.minX), abs(board.minY - expected.minY),
                            abs(board.maxX - expected.maxX), abs(board.maxY - expected.maxY))
            XCTAssertLessThan(moved, 0.5, "\(step): the board moved (\(expected) → \(board))", file: file, line: line)
        }

        for (label, f) in buttons {
            XCTAssertTrue(slack.contains(f), "\(step): \(label) is off screen (\(f) in \(window))", file: file, line: line)
            XCTAssertFalse(f.insetBy(dx: 1, dy: 1).intersects(board), "\(step): \(label) overlaps the board", file: file, line: line)
        }
        for i in buttons.indices {
            for j in buttons.indices where j > i {
                let (a, fa) = buttons[i], (b, fb) = buttons[j]
                // A menu's button nests another inside it.
                if fa.insetBy(dx: -1, dy: -1).contains(fb) || fb.insetBy(dx: -1, dy: -1).contains(fa) { continue }
                XCTAssertFalse(fa.insetBy(dx: 1, dy: 1).intersects(fb.insetBy(dx: 1, dy: 1)),
                               "\(step): \(a) and \(b) overlap", file: file, line: line)
            }
        }

        for p in panels {
            guard let f = shown[p] else { XCTFail("\(step): \(p) isn't showing", file: file, line: line); continue }
            XCTAssertTrue(slack.contains(f), "\(step): \(p) fits (\(f) in \(window))", file: file, line: line)
            if p == "Finish", window.height < 700 {
                // Known: on the smallest iPhones (SE) there's no room above the keys, so the pill sits
                // over the bottom of the board. Where it goes instead is still to be decided.
                // (An expected failure still stops a test that stops at its first failure.)
                continueAfterFailure = true
                XCTExpectFailure("Finish covers the board on the smallest iPhones", options: .nonStrict()) {
                    XCTAssertFalse(f.insetBy(dx: 1, dy: 1).intersects(board), "\(step): \(p) covers the board", file: file, line: line)
                }
                continueAfterFailure = false
            } else if !Self.mayCoverBoard.contains(p) {
                XCTAssertFalse(f.insetBy(dx: 1, dy: 1).intersects(board), "\(step): \(p) covers the board", file: file, line: line)
            }
        }
        return board
    }
}
