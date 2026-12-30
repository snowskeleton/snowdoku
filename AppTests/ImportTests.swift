import CoreImage
import Foundation
import Testing
import UIKit
import SudokuCore
@testable import Snowdoku

/// Puzzle import: reading a grid from text, checking it, fixing it, and the imported game's slot
/// and title. Reading pictures is in `ImageImportTests`.
@MainActor @Suite struct ImportTests {
    static let puzzle = "530070000600195000098000060800060003400803001700020006060000280000419005000080079"
    static var digits: [UInt8] { Grid(puzzle)!.cells }

    static func cell(_ r: Int, _ c: Int) -> Int { (r - 1) * 9 + c - 1 }

    /// Where a reading differs from the puzzle, for a readable failure.
    static func differences(_ r: GridReading, _ expected: [UInt8] = digits) -> [String] {
        (0..<81).filter { r.digits[$0] != expected[$0] }.map { "r\($0 / 9 + 1)c\($0 % 9 + 1): read \(r.digits[$0]), is \(expected[$0])" }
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

    /// A second picture with no puzzle in it leaves the one under review alone.
    @Test func aPictureWithNoSudokuKeepsTheGrid() {
        let draft = ImportDraft()
        draft.read(text: Self.puzzle)
        draft.take(GridReading())
        #expect(draft.digits == Self.digits && draft.started && draft.message != nil)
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
        #expect(other.slot == .random(other.level!))
    }
}
