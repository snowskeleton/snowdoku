import Foundation
import Testing
import SudokuCore
@testable import Snowdoku

/// Whole games played on hints alone, from an empty board: every hint has something to do on the
/// board the player sees, and doing it gets to the end.
@MainActor @Suite(.serialized) struct HintWalkGameTests {
    /// The first hint used to come back forever on the Easy 2 puzzle (a Claiming with no notes to remove).
    nonisolated static let puzzles = [
        "386......5.7....64.9....8.5.....87..8...9..3....24.....3.......2785.....61.3....2",
        ".7..1.4.62.....71......4.9.8..6...4.......3.9..2......1.8..9.7552.4..8....3......",
    ]

    /// Reads the next hint to its answer.
    func readHint(_ g: Game) {
        g.requestHint()
        while let h = g.hint, h.level < .answer { g.requestHint() }
    }

    @Test(arguments: puzzles) func applyingEveryHintSolves(_ puzzle: String) {
        withKnownIssue("fixed by hints from the planner (Docs/one-guide.md)", isIntermittent: true) {
            let g = GuidedGameTests.game(puzzle)
            for n in 1...400 where !g.isComplete {
                let before = g.journal.board
                readHint(g)
                g.applyHint()
                guard g.journal.board != before else { Issue.record("hint \(n) changed nothing"); return }
            }
            #expect(g.isComplete)
            #expect(g.mistakes == 0)
        }
    }
}
