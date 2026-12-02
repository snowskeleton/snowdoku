import UIKit
import XCTest

/// Importing a puzzle: pasting text or a screenshot through the system Paste button, fixing a
/// misread digit, typing a puzzle in, and playing the result (which Continue then resumes).
final class ImportPuzzleTests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    static let puzzle = "530070000600195000098000060800060003400803001700020006060000280000419005000080079"

    /// Opens Import from Home, with no saved games (so Continue can only be the imported one).
    func openImport() -> XCUIApplication {
        let app = XCUIApplication.forTesting()
        app.launchArguments = ["-padLayout", "twoPads", "-resetGames"]
        app.launch()
        let row = app.buttons["importPuzzle"]
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        row.tap()
        XCTAssertTrue(app.navigationBars["Import Puzzle"].waitForExistence(timeout: 5))
        return app
    }

    func paste(_ app: XCUIApplication) {
        let button = app.buttons["Paste"].firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 5))
        button.tap()
    }

    /// Waits until the status line says `text`.
    func waitForStatus(_ app: XCUIApplication, _ text: String, timeout: TimeInterval = 20) {
        let status = app.staticTexts["import.status"]
        XCTAssertTrue(status.waitForExistence(timeout: timeout))
        let shows = expectation(for: NSPredicate(format: "label CONTAINS %@", text), evaluatedWith: status)
        wait(for: [shows], timeout: timeout)
    }

    func importCell(_ app: XCUIApplication, _ r: Int, _ c: Int) -> XCUIElement {
        app.descendants(matching: .any)["import.cell.\((r - 1) * 9 + c - 1)"]
    }

    func boardCell(_ app: XCUIApplication, _ r: Int, _ c: Int) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", "Row \(r), column \(c),")).firstMatch
    }

    func testPastedTextPlaysAndContinues() {
        UIPasteboard.general.string = Self.puzzle
        let app = openImport()
        paste(app)
        waitForStatus(app, "Ready to play")
        XCTAssertEqual(importCell(app, 1, 1).label, "Row 1, column 1, 5")
        app.buttons["import.play"].tap()
        XCTAssertTrue(app.navigationBars["Imported"].waitForExistence(timeout: 30))
        XCTAssertTrue(boardCell(app, 1, 2).label.contains("3"))
        // Leaving the board goes Home (the import screen is gone), and Continue resumes the game.
        app.navigationBars.buttons.firstMatch.tap()
        let resume = app.buttons["continue"]
        XCTAssertTrue(resume.waitForExistence(timeout: 5))
        XCTAssertTrue(resume.label.contains("Imported"), resume.label)
        resume.tap()
        XCTAssertTrue(app.navigationBars["Imported"].waitForExistence(timeout: 10))
    }

    func testPastedScreenshotIsRead() {
        UIPasteboard.general.image = Self.screenshot(Self.puzzle)
        let app = openImport()
        paste(app)
        waitForStatus(app, "Ready to play", timeout: 30)
        XCTAssertEqual(importCell(app, 1, 1).label, "Row 1, column 1, 5")
        XCTAssertEqual(importCell(app, 9, 9).label, "Row 9, column 9, 9")
        XCTAssertEqual(importCell(app, 1, 3).label, "Row 1, column 3, empty")
        // The straightened photo is there to compare against.
        app.segmentedControls["import.show"].buttons["Photo"].tap()
        XCTAssertTrue(app.images["import.photo"].waitForExistence(timeout: 5))
    }

    func testFixingAMisreadDigit() {
        UIPasteboard.general.string = Self.puzzle
        let app = openImport()
        paste(app)
        waitForStatus(app, "Ready to play")
        importCell(app, 1, 3).tap()
        app.buttons["import.digit.5"].tap()
        waitForStatus(app, "Two 5s in row 1")
        XCTAssertFalse(app.buttons["import.play"].isEnabled)
        app.buttons["import.erase"].tap()
        waitForStatus(app, "Ready to play")
        XCTAssertTrue(app.buttons["import.play"].isEnabled)
    }

    func testTypingAPuzzleIn() {
        let app = openImport()
        app.buttons["import.type"].tap()
        waitForStatus(app, "Select a cell")
        // The first cell starts selected.
        app.buttons["import.digit.5"].tap()
        XCTAssertEqual(importCell(app, 1, 1).label, "Row 1, column 1, 5")
        waitForStatus(app, "1 clue so far")
        XCTAssertFalse(app.buttons["import.play"].isEnabled)
    }

    /// A phone screenshot of a sudoku: a title, the grid, and a number pad that mustn't be read.
    static func screenshot(_ puzzle: String) -> UIImage {
        let size = CGSize(width: 1179, height: 2556)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            UIColor(white: 0.95, alpha: 1).setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
            NSAttributedString(string: "Hard 3     04:12", attributes: [.font: UIFont.boldSystemFont(ofSize: 60)]).draw(at: CGPoint(x: 60, y: 160))
            let origin = CGPoint(x: 30, y: 420), side: CGFloat = 1120, cell = side / 9
            UIColor.white.setFill()
            ctx.fill(CGRect(origin: origin, size: CGSize(width: side, height: side)))
            for (i, ch) in puzzle.enumerated() {
                guard let v = ch.wholeNumberValue, v > 0 else { continue }
                let s = NSAttributedString(string: "\(v)", attributes: [.font: UIFont.systemFont(ofSize: cell * 0.62)])
                let b = s.size()
                s.draw(at: CGPoint(x: origin.x + (CGFloat(i % 9) + 0.5) * cell - b.width / 2, y: origin.y + (CGFloat(i / 9) + 0.5) * cell - b.height / 2))
            }
            UIColor.black.setStroke()
            for k in 0...9 {
                let path = UIBezierPath()
                path.lineWidth = k % 3 == 0 ? 5 : 1.5
                let at = CGFloat(k) * cell
                path.move(to: CGPoint(x: origin.x + at, y: origin.y)); path.addLine(to: CGPoint(x: origin.x + at, y: origin.y + side))
                path.move(to: CGPoint(x: origin.x, y: origin.y + at)); path.addLine(to: CGPoint(x: origin.x + side, y: origin.y + at))
                path.stroke()
            }
            for d in 1...9 {
                NSAttributedString(string: "\(d)", attributes: [.font: UIFont.systemFont(ofSize: 110), .foregroundColor: UIColor.systemBlue])
                    .draw(at: CGPoint(x: 70 + (d - 1) * 125, y: 1700))
            }
        }
    }
}
