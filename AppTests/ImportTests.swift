import CoreImage
import Foundation
import Testing
import UIKit
import SudokuCore
@testable import Snowdoku

/// Puzzle import: reading a grid from pictures (Vision, on the simulator), from text, checking
/// it, fixing it, and the imported game's slot and title.
@MainActor @Suite struct ImportTests {
    static let puzzle = "530070000600195000098000060800060003400803001700020006060000280000419005000080079"
    static var digits: [UInt8] { Grid(puzzle)!.cells }

    static func cell(_ r: Int, _ c: Int) -> Int { (r - 1) * 9 + c - 1 }

    /// Where a reading differs from the puzzle, for a readable failure.
    static func differences(_ r: GridReading, _ expected: [UInt8] = digits) -> [String] {
        (0..<81).filter { r.digits[$0] != expected[$0] }.map { "r\($0 / 9 + 1)c\($0 % 9 + 1): read \(r.digits[$0]), is \(expected[$0])" }
    }

    // MARK: Reading pictures

    @Test func readsAScreenshotOfJustTheGrid() async {
        let r = await GridReader.read(CIImage(image: SudokuPicture.grid(Self.puzzle))!)
        #expect(Self.differences(r) == [])
        #expect(r.unsure.isEmpty)
        #expect(r.image != nil)
    }

    @Test func readsAPhoneScreenshotAroundTheGrid() async {
        // The number pad below the grid must not be read as clues.
        let r = await GridReader.read(CIImage(image: SudokuPicture.screenshot(Self.puzzle))!)
        #expect(Self.differences(r) == [])
    }

    @Test func readsDarkMode() async {
        var style = SudokuPicture.Style()
        style.dark = true
        let r = await GridReader.read(CIImage(image: SudokuPicture.screenshot(Self.puzzle, style: style))!)
        #expect(Self.differences(r) == [])
    }

    @Test func leavesOutNotesAndColoredEntries() async {
        var style = SudokuPicture.Style()
        style.notes = [Self.cell(1, 3): [1, 2, 4], Self.cell(1, 4): [2, 6], Self.cell(3, 1): [1, 2], Self.cell(9, 1): [1, 2, 3]]
        style.entries = [Self.cell(1, 6): 8, Self.cell(1, 7): 9]
        let r = await GridReader.read(CIImage(image: SudokuPicture.grid(Self.puzzle, style: style))!)
        #expect(Self.differences(r) == [])
        #expect(r.leftOut == [Self.cell(1, 6): 8, Self.cell(1, 7): 9])
    }

    @Test func readsATiltedBlurryPhoto() async {
        let r = await GridReader.read(SudokuPicture.photo(Self.puzzle))
        #expect(Self.differences(r) == [])
    }

    /// Real screenshots of Snowdoku itself (`Fixtures/`), as a player would paste them.
    static func fixture(_ name: String) throws -> CIImage {
        let bundle = try #require(Bundle.allBundles.first { $0.bundleURL.pathExtension == "xctest" })
        let url = try #require(bundle.url(forResource: name, withExtension: "png"))
        return try #require(CIImage(contentsOf: url))
    }

    @Test func readsAScreenshotFullOfNotes() async throws {
        // Centered and gridded notes, a selected cell with its tint and outline, faint hairlines.
        let r = await GridReader.read(try Self.fixture("screenshot-notes"))
        let givens = "..7....13" + "6....19.." + "..526..7." + "....54.3." + "2........" + "...38...6" + ".7......2" + "8..4....." + "..4..5..9"
        #expect(Self.differences(r, Grid(givens)!.cells) == [])
        #expect(r.leftOut.isEmpty)
    }

    @Test func readsADarkScreenshotWithEntries() async throws {
        // The player's blue entries are left out, and every one of them is right.
        let r = await GridReader.read(try Self.fixture("screenshot-dark-entries"))
        #expect(Self.differences(r) == [])
        let solution = try #require(BruteForce.solution(Grid(Self.puzzle)!))
        #expect(r.leftOut.count == 21)
        #expect(r.leftOut.allSatisfy { solution[$0.key] == Int($0.value) })
    }

    @Test func aPictureWithoutAGridReadsNothing() async {
        let blank = UIGraphicsImageRenderer(size: CGSize(width: 400, height: 300)).image { ctx in
            UIColor.white.setFill(); ctx.fill(CGRect(x: 0, y: 0, width: 400, height: 300))
        }
        let r = await GridReader.read(CIImage(image: blank)!)
        #expect(r.count == 0)
    }

    // MARK: Text

    @Test func readsTextGrids() {
        #expect(ImportDraft.grid(fromText: Self.puzzle) == Self.digits)
        let dotted = Self.puzzle.replacingOccurrences(of: "0", with: ".")
        #expect(ImportDraft.grid(fromText: dotted + "\n") == Self.digits)
        // Nine lines with box borders, as some apps copy a grid.
        let rows = stride(from: 0, to: 81, by: 9).map { i -> String in
            let r = Array(dotted)[i..<i + 9]
            return "\(String(r[i..<i + 3])) | \(String(r[(i + 3)..<(i + 6)])) | \(String(r[(i + 6)..<(i + 9)]))"
        }
        let boxed = [rows[0], rows[1], rows[2], "------+-------+------", rows[3], rows[4], rows[5], "------+-------+------", rows[6], rows[7], rows[8]].joined(separator: "\n")
        #expect(ImportDraft.grid(fromText: boxed) == Self.digits)
        #expect(ImportDraft.grid(fromText: "Puzzle: " + Self.puzzle) == Self.digits)
        #expect(ImportDraft.grid(fromText: String(Self.puzzle.dropLast())) == nil)
        #expect(ImportDraft.grid(fromText: "hello") == nil)
    }

    // MARK: Checking

    @Test func checksTheGrid() {
        #expect(ImportStatus.check([UInt8](repeating: 0, count: 81)) == .empty)
        var d = Self.digits
        #expect(ImportStatus.check(d) == .ready(solution: BruteForce.solution(Grid(cells: d))!))
        d[Self.cell(1, 3)] = 5   // a second 5 in row 1
        guard case .clash(let cells, let text) = ImportStatus.check(d) else { Issue.record("no clash"); return }
        #expect(cells == [Self.cell(1, 1), Self.cell(1, 3)])
        #expect(text == "Two 5s in row 1.")
        var few = [UInt8](repeating: 0, count: 81)
        few[0] = 1; few[40] = 2
        #expect(ImportStatus.check(few) == .tooFew(2))
        var open = Self.digits
        for c in [Self.cell(1, 1), Self.cell(1, 2), Self.cell(2, 1), Self.cell(5, 1), Self.cell(9, 9), Self.cell(8, 9), Self.cell(9, 8)] { open[c] = 0 }
        #expect(ImportStatus.check(open) == .multipleSolutions)
        var stuck = Self.digits
        stuck[Self.cell(1, 3)] = 1   // breaks no rule, but the only solution has a 4 there
        #expect(ImportStatus.check(stuck) == .noSolution)
    }

    // MARK: Editing

    @Test func editsTheDraft() async {
        let draft = ImportDraft()
        #expect(draft.read(text: Self.puzzle))
        #expect(draft.started)
        draft.selected = Self.cell(1, 3)
        draft.enter(5)
        if case .clash = draft.status {} else { Issue.record("expected a clash, got \(draft.status)") }
        draft.enter(5)   // the same digit again clears it, as on the board
        #expect(draft.digits[Self.cell(1, 3)] == 0)
        draft.enter(4, toggles: false)
        draft.enter(4, toggles: false)
        #expect(draft.digits[Self.cell(1, 3)] == 4, "typing doesn't toggle")
        draft.selected = 80
        draft.move(by: 1)
        #expect(draft.selected == 0, "moving past the end wraps")
        #expect(!draft.read(text: "nope"))
        #expect(draft.message != nil)
    }

    @Test func checksInTheBackgroundThenIsReady() async throws {
        let draft = ImportDraft()
        draft.read(text: Self.puzzle)
        for _ in 0..<100 where !draft.status.isReady { try await Task.sleep(for: .milliseconds(20)) }
        #expect(draft.status.isReady)
    }

    @Test func putsBackLeftOutDigits() async {
        var style = SudokuPicture.Style()
        style.entries = [Self.cell(1, 6): 8]
        let draft = ImportDraft()
        await draft.read(CIImage(image: SudokuPicture.grid(Self.puzzle, style: style))!)
        #expect(draft.leftOut == [Self.cell(1, 6): 8])
        #expect(draft.digits[Self.cell(1, 6)] == 0)
        draft.restoreLeftOut()
        #expect(draft.digits[Self.cell(1, 6)] == 8)
        #expect(draft.leftOut.isEmpty)
    }

    // MARK: The game

    @Test func anImportedGameHasItsOwnSlot() throws {
        let grid = Grid(Self.puzzle)!
        let solution = try #require(BruteForce.solution(grid))
        let game = Game(GeneratedPuzzle(puzzle: grid, solution: solution, rating: Rater.rate(grid, solution: solution)), imported: true)
        #expect(game.slot == .imported)
        #expect(game.title == "Imported")
        let restored = Game(record: game.record)
        #expect(restored.imported)
        #expect(restored.slot == .imported)
        let saved = SavedGame(record: game.record, savedAt: .now)
        #expect(saved.title == "Imported · \(game.levelName)")
        // Other games don't carry the flag in their saves.
        let other = Game(GeneratedPuzzle(puzzle: grid, solution: solution, rating: Rater.rate(grid, solution: solution)))
        #expect(other.record.imported == nil)
        #expect(other.slot == .random(other.difficulty))
    }
}
