import Foundation
import Testing
@testable import SudokuCore

/// Whole games played by someone who does what hints say, a few puzzles a level.
@Suite struct WholeGameTests {
    @Test func doingWhatHintsSaySolves() throws {
        var solved: [Bool] = []
        for b in try GuidedSolveTests.sample() {
            var p = GuidedSolveTests.Player(b.puzzle, solution: BruteForce.solution(b.puzzle)!)
            for _ in 0..<600 where p.journal.values.contains(0) {
                let before = p.journal.board
                let q = p.position
                switch HintEngine.hint(values: q.values, notes: q.notes, everNoted: q.everNoted, ruledOut: q.ruledOut, givens: q.givens,
                                       solution: q.solution, method: .snyder, level: b.rating.techniqueLevel) {
                case .unfinishedNotes(let u): for x in u.additions { p.toggle(x) }
                case .missingCandidates(let xs): for x in xs { p.toggle(x) }
                case .step(let s, _):
                    for x in s.notesToWrite { p.toggle(x) }
                    for x in s.eliminations where p.journal.notes[x.cell] & Mask.bit(x.digit) != 0 { p.toggle(x) }
                    for x in s.placements { p.run(.place(digit: x.digit, cell: x.cell)) }
                default: break
                }
                if p.journal.board == before { break }
            }
            solved.append(p.journal.values == p.solution.cells)
        }
        withKnownIssue("fixed by hints from the planner (Docs/one-guide.md)") {
            #expect(!solved.contains(false), "\(solved.count { !$0 }) of \(solved.count) got stuck")
        }
    }
}

extension GuidedSolveTests.Player {
    /// A tap on one note.
    mutating func toggle(_ x: Candidate) { run(.toggleNote(digit: x.digit, cell: x.cell, kind: .grid, confirms: false)) }
}
