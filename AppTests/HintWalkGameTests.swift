import Foundation
import Testing
import SudokuCore
@testable import Snowdoku

/// Whole games played on hints alone, from an empty board: every hint has something to do on the
/// board the player sees, and doing it gets to the end.
@MainActor @Suite(.serialized) struct HintWalkGameTests {
    /// A Medium 1 whose hints once came back forever (a Claiming with no notes to remove), and a Medium 2.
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

    /// Half of a hint done by hand, one note at a time: the next hint is the other half, at the level the
    /// player had got to. Taking notes back out as asked counts, even ones only just written.
    @Test(arguments: puzzles) func aHintPartDoneComesBackAsTheRest(_ puzzle: String) {
        let g = GuidedGameTests.game(puzzle)
        var halves = 0
        for _ in 1...400 where !g.isComplete {
            readHint(g)
            guard case .move(let m)? = g.hint?.hint else { Issue.record("no move"); return }
            g.hint = nil
            guard m.isNotes, m.items.count > 1 else {
                g.requestHint()
                g.applyHint()
                continue
            }
            halves += 1
            g.clearSelection()
            for x in m.items.dropLast() { g.toggleNote(x.digit, at: x.cell) }
            g.requestHint()
            guard let h = g.hint, case .move(let rest) = h.hint else { Issue.record("no rest"); return }
            #expect(rest.items == [m.items.last!] && rest.isPartDone && h.level == .answer, "\(m.text)")
            g.applyHint()
        }
        #expect(halves > 10 && g.isComplete && g.mistakes == 0)
    }
}
