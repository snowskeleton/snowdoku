import Foundation
import Testing
import SudokuCore
@testable import Snowdoku

/// A hint the player carried out only in part comes back as what's left of it, instead of a fresh
/// (and often harder) move, for hints that read full notes (`HintEngine`). The rule itself is tested in
/// the engine (`UnfinishedStepTests`); planned hints are in `HintWalkGameTests`.
@MainActor @Suite(.serialized) struct UnfinishedHintGameTests {
    /// The Medium 4 puzzle whose half-applied Unique Rectangle led to this.
    static let puzzle = "089004005005006200100800000098200000700008320200100750001000000800460000000000430"

    func game() -> Game {
        UserDefaults.standard.setVolatileDomain(["smartEntry": false, "delayMistakes": false, "autoRemoveNotes": true, "solvingMethod": "fullNotes"],
                                                forName: UserDefaults.argumentDomain)
        let grid = Grid(Self.puzzle)!
        guard case .unique(let solution) = BruteForce.analyze(grid) else { fatalError("not unique") }
        let g = Game(GeneratedPuzzle(puzzle: grid, solution: solution, rating: Rater.rate(grid, solution: solution)))
        g.fillAllNotes()
        return g
    }

    /// Applies hints until one removes two or more notes, and returns it shown at the technique
    /// level (or left at the nudge).
    func stepWithSeveralEliminations(_ g: Game, nudgeOnly: Bool = false) -> Step {
        for _ in 0..<200 {
            g.requestHint()
            guard case .step(let s, _) = g.hint?.hint else { Issue.record("no step: \(String(describing: g.hint?.hint))"); break }
            if s.placements.isEmpty && s.eliminations.count >= 2 {
                if nudgeOnly { return s }
                g.requestHint()
                #expect(g.hint?.level == .technique)
                return s
            }
            while g.hint!.level < .answer { g.requestHint() }
            g.applyHint()
        }
        fatalError("no step with several eliminations")
    }

    @Test func doingPartOfAHintBringsBackTheRest() {
        let g = game()
        let s = stepWithSeveralEliminations(g)
        g.hint = nil
        let done = s.eliminations[0]
        g.toggleNote(done.digit, at: done.cell)
        g.requestHint()
        guard let h = g.hint, case .step(let rest, _) = h.hint else { Issue.record("no hint"); return }
        #expect(h.unfinished)
        #expect(h.level == .technique, "back where the player had got")
        #expect(rest.technique == s.technique)
        #expect(Set(rest.eliminations) == Set(s.eliminations.dropFirst()))
        while g.hint!.level < .answer { g.requestHint() }
        g.applyHint()
        #expect(s.eliminations.allSatisfy { g.notes[$0.cell] & Mask.bit($0.digit) == 0 })
        g.requestHint()
        #expect(g.hint?.unfinished == false, "finished: on to the next move")
    }

    @Test func aNudgeAloneDoesntCount() {
        let g = game()
        let s = stepWithSeveralEliminations(g, nudgeOnly: true)
        g.hint = nil
        // The nudge points nowhere, so doing part of the step was the player's own find.
        let done = s.eliminations[0]
        g.toggleNote(done.digit, at: done.cell)
        g.requestHint()
        #expect(g.hint?.unfinished == false)
    }
}
