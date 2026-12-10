import Foundation
import Testing
import SudokuCore
@testable import Snowdoku

/// The game menu's model side: Shuffle carries the whole game over, highlights are saved, and
/// Restart takes the board back to the start.
@MainActor @Suite(.serialized) struct GameMenuGameTests {
    static let puzzle = SmartEntryGameTests.puzzle
    let game: Game

    init() {
        UserDefaults.standard.setVolatileDomain(["smartEntry": false, "autoRemoveNotes": true, "delayMistakes": false, "protectValues": false],
                                                forName: UserDefaults.argumentDomain)
        let grid = Grid(Self.puzzle)!
        guard case .unique(let solution) = BruteForce.analyze(grid) else { fatalError("not unique") }
        game = Game(GeneratedPuzzle(puzzle: grid, solution: solution, rating: Rater.rate(grid, solution: solution)))
    }

    /// The first empty cell, with its answer.
    var empty: Int { (0..<81).first { game.values[$0] == 0 }! }

    @Test func shuffleMovesEverythingTogether() {
        let c = empty, d = game.solution[c]
        game.place(d, at: c)
        game.fillNotes()
        game.highlighting = .color(.green)
        game.tapCell(0)
        game.highlighting = nil
        let before = (values: game.values, notes: game.notes, solution: game.solution.cells, givens: game.givens)

        var rng = SystemRandomNumberGenerator()
        let t = GridTransform.random(using: &rng)
        game.shuffle(t)
        #expect(game.values == t.cells(before.values.map(t.digit)))
        #expect(game.notes == t.cells(before.notes.map(t.mask)))
        #expect(game.solution.cells == t.cells(before.solution.map(t.digit)))
        #expect(game.givens == CellSet(before.givens.map(t.cell)))
        #expect(game.highlight(t.cell(0)) == .green)
        #expect(game.conflicts.isEmpty && !(0..<81).contains { game.isWrong($0) })
        // Undo still takes back Fill, then the digit, where they are now.
        game.undo(); game.undo()
        #expect(game.values[t.cell(c)] == 0)
    }

    @Test func highlightsAreSavedWithTheGame() throws {
        game.highlighting = .color(.purple)
        game.tapCell(10)
        let loaded = Game(record: try JSONDecoder().decode(GameRecord.self, from: JSONEncoder().encode(game.record)))
        #expect(loaded.highlight(10) == .purple)
        game.clearHighlights()
        #expect(game.record.highlights == nil)
    }

    @Test func undoLeavesHighlightsAlone() {
        game.place(game.solution[empty], at: empty)
        game.highlighting = .color(.blue)
        game.tapCell(5)
        game.undo()
        #expect(game.highlight(5) == .blue)
    }

    @Test func restartClearsTheBoardForGood() {
        game.place(game.solution[empty], at: empty)
        game.fillNotes()
        game.restart()
        #expect(game.values == Grid(Self.puzzle)!.cells)
        #expect(game.notes.allSatisfy { $0 == 0 })
        #expect(!game.canUndo && !game.canRedo)
    }
}
