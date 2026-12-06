import Foundation
import Testing
import SudokuCore
@testable import Snowdoku

/// Auto-complete places digits the way the player does: with "remove notes when placing a
/// digit" on, each placement takes its peers' copies of the digit as it goes. Each digit adds
/// half a second to the clock.
@MainActor @Suite(.serialized) struct AutoCompleteGameTests {
    /// An Easy 1 puzzle from the bank (auto-complete is offered only above Beginner).
    static let puzzle = "12.......3...7......72.893..12.8......39....8.986..1............5...6..4..63.2.8."

    func game(autoRemove: Bool) -> Game {
        UserDefaults.standard.setVolatileDomain(["smartEntry": false, "autoRemoveNotes": autoRemove, "delayMistakes": false,
                                                 "autoComplete": true, "autoCompleteThreshold": 15],
                                                forName: UserDefaults.argumentDomain)
        let grid = Grid(Self.puzzle)!
        guard case .unique(let solution) = BruteForce.analyze(grid) else { fatalError("not unique") }
        let g = Game(GeneratedPuzzle(puzzle: grid, solution: solution, rating: Rater.rate(grid, solution: solution)))
        // Every cell but the last ten from the solution, then the remaining cells' candidates as notes.
        let empties = (0..<81).filter { g.values[$0] == 0 }
        for c in empties.dropLast(10) { g.place(solution[c], at: c) }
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
        g.undo()
        #expect(g.journal.board == before)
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
}
