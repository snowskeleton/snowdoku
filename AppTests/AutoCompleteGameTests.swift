import Foundation
import Testing
import SudokuCore
@testable import Snowdoku

/// Auto-complete places digits the way the player does: with "remove notes when placing a
/// digit" on, each placement takes its peers' copies of the digit as it goes. Each digit adds
/// half a second to the clock.
@MainActor @Suite(.serialized) struct AutoCompleteGameTests {
    /// An Easy 1 puzzle from the bank (auto-complete is offered only above Beginner).
    static let puzzle = "....9..........392..1....7.4..8.91..8.5.......93.61..5.....8...25.3....6.4....5.."

    /// A Beginner 1 puzzle from the bank.
    static let beginner = "...35.2.......8.315.......7..8..4..2.5..8.14.1...9..8......2...69......48....697."

    func game(autoRemove: Bool, puzzle: String = Self.puzzle, leaving: Int = 10) -> Game {
        UserDefaults.standard.setVolatileDomain(["smartEntry": false, "autoRemoveNotes": autoRemove, "delayMistakes": false,
                                                 "autoComplete": true, "autoCompleteThreshold": 15],
                                                forName: UserDefaults.argumentDomain)
        let grid = Grid(puzzle)!
        guard case .unique(let solution) = BruteForce.analyze(grid) else { fatalError("not unique") }
        let g = Game(GeneratedPuzzle(puzzle: grid, solution: solution, rating: Rater.rate(grid, solution: solution)))
        // Every cell but the last `leaving` from the solution, then the remaining cells' candidates as notes.
        let empties = (0..<81).filter { g.values[$0] == 0 }
        for c in empties.dropLast(leaving) { g.place(solution[c], at: c) }
        g.fillNotes()
        return g
    }

    /// Replays the auto-complete action one placement at a time (its digit, then the peer notes
    /// it took) and returns, after each, the empty cells holding a note for a digit already placed
    /// among their peers.
    func staleNotes(in g: Game, from start: [CellState]) -> [Int] {
        var board = start
        var stale: [Int] = []
        let changes = g.journal.latestAction!.changes
        for (i, ch) in changes.enumerated() {
            board[ch.cell] = ch.after
            guard i == changes.count - 1 || changes[i + 1].cause == .direct else { continue }
            for c in 0..<81 where board[c].value == 0 {
                for p in Geometry.peers[c] where board[p].value != 0 && board[c].notes & Mask.bit(Int(board[p].value)) != 0 {
                    stale.append(c)
                }
            }
        }
        return stale
    }

    @Test func autoCompleteRemovesPeerNotesAsItGoes() async {
        let g = game(autoRemove: true)
        #expect(g.canAutoComplete)
        let start = g.journal.board
        await g.autoComplete(animated: false)
        #expect(g.isComplete)
        #expect(g.journal.latestAction!.changes.contains { $0.cause == .autoRemoved })
        #expect(staleNotes(in: g, from: start).isEmpty)
    }

    @Test func autoCompleteLeavesPeerNotesWhenTheSettingIsOff() async {
        let g = game(autoRemove: false)
        #expect(g.canAutoComplete)
        await g.autoComplete(animated: false)
        #expect(g.isComplete)
        #expect(!g.journal.latestAction!.changes.contains { $0.cause == .autoRemoved })
    }

    @Test func autoCompleteIsStillOneUndoStep() async {
        let g = game(autoRemove: true)
        let before = g.journal.board
        await g.autoComplete(animated: false)
        var j = g.journal
        j.undo(at: 0)
        #expect(j.board == before)
        g.undo()
        #expect(g.isComplete && !g.values.contains(0), "a solved board stays solved")
    }

    /// Nothing else changes the board, or asks for a hint, while Finish fills it, and leaving finishes it.
    @Test func nothingInterruptsFinish() async {
        let g = game(autoRemove: true)
        let run = Task { await g.autoComplete(animated: true) }
        while !g.autoCompleting { await Task.yield() }
        let board = g.values
        g.requestHint(); g.fillNotes(); g.fillAllNotes(); g.clearAllNotes()
        let c = (0..<81).first { g.values[$0] == 0 }!
        g.place(g.solution[c], at: c)
        g.toggleNote(1, at: c)
        g.resumeClock()
        #expect(g.values == board && g.hint == nil && g.hintsUsed == 0 && g.isPaused)
        g.finishNow()
        #expect(g.isComplete && !g.autoCompleting)
        let seconds = g.elapsed()
        await run.value
        #expect(g.elapsed() == seconds)
    }

    @Test func eachDigitAddsHalfASecond() async {
        let g = game(autoRemove: true)
        let empty = g.values.filter { $0 == 0 }.count
        g.pauseClock()
        let before = g.elapsed()
        await g.autoComplete(animated: false)
        #expect(g.isComplete)
        #expect(abs(g.elapsed() - before - Double(empty) * 0.5) < 0.001)
    }

    // MARK: When Finish is offered

    @Test func offeredWithFewCellsLeft() {
        #expect(game(autoRemove: true).canAutoComplete)
    }

    @Test func notOfferedWithAWrongDigit() {
        let g = game(autoRemove: true)
        let c = (0..<81).first { g.values[$0] == 0 }!
        let wrong = (1...9).first { $0 != g.solution[c] }!
        g.place(wrong, at: c)
        #expect(!g.canAutoComplete)
    }

    @Test func notOfferedWithManyCellsLeft() {
        #expect(!game(autoRemove: true, leaving: 30).canAutoComplete)
    }

    @Test func notOfferedOnBeginner() {
        #expect(!game(autoRemove: true, puzzle: Self.beginner).canAutoComplete)
    }
}
