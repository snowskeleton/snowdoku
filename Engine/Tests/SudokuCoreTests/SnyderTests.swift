import Testing
@testable import SudokuCore

@Suite struct SnyderTests {
    /// Snyder order: box hidden singles first and naked singles last. Full notes: naked singles
    /// first. Both have every strategy, once.
    @Test func twoOrders() {
        let snyder = HumanSolver.allStrategies.map(\.technique)
        let full = HumanSolver.fullNotesStrategies.map(\.technique)
        #expect(Set(snyder) == Set(full) && snyder.count == full.count)
        #expect(snyder.firstIndex(of: .hiddenSingleBox)! < snyder.firstIndex(of: .pairSingleBox)!)
        #expect(snyder.firstIndex(of: .pairSingleLine)! < snyder.firstIndex(of: .nakedSingle)!)
        #expect(full.firstIndex(of: .nakedSingle)! < full.firstIndex(of: .hiddenSingleBox)!)
        #expect(Technique.pairSingleBox.level == .easy && Technique.nakedSingle.level == .beginner)
        // Easy, but still a single: its drills have no notes.
        #expect(Technique.pairSingleBox.isSingle && Technique.pairSingleLine.isSingle)
        #expect(HumanSolver(method: .fullNotes).strategies.map(\.technique) == full)
    }

    @Test func fullNotesOrderIsSound() {
        var rng = SplitMix64(seed: 99)
        for _ in 0..<60 {
            let (p, s) = Generator.makePuzzle(using: &rng)
            _ = assertSound(p, solution: s, solver: HumanSolver(method: .fullNotes))
        }
    }

    /// A Pair Single is never a plain hidden single: its digit has two or more spots in the house,
    /// and the step shows the marks that rule out all but one.
    @Test func pairSinglesNeedTheirMarks() {
        var rng = SplitMix64(seed: 31)
        var found = 0
        for _ in 0..<80 {
            let (p, s) = Generator.makePuzzle(using: &rng)
            var board = Board(p)
            while !board.isSolved, let step = HumanSolver().nextStep(board) {
                if step.technique == .pairSingleBox || step.technique == .pairSingleLine {
                    found += 1
                    let pl = step.placements[0], h = step.houses[0]
                    #expect(pl.digit == s[pl.cell])
                    #expect(board.positions(pl.digit, h).count >= 2, "\(step.explanation)")
                    #expect(step.highlights.contains { $0.role == .secondary }, "\(step.explanation)")
                    #expect(step.explanation.hasPrefix("Box") || step.explanation.hasPrefix("r"), "\(step.explanation)")
                }
                board.apply(step)
            }
        }
        #expect(found > 30, "found \(found)")
    }

    /// Smart Entry enters a Pair Single once the player has noted its pairs, and not before: the
    /// pairs are pointing (or a hidden pair) that Smart Entry counts once they're noted.
    @Test func smartEntryEntersAPairSingleOnceThePairsAreNoted() {
        var rng = SplitMix64(seed: 77)
        var checked = 0
        for _ in 0..<80 where checked < 20 {
            let (p, _) = Generator.makePuzzle(using: &rng)
            var board = Board(p)
            while !board.isSolved, let step = HumanSolver().nextStep(board) {
                // Only positions reached by placements alone, so the board's candidates are the plain ones.
                guard step.eliminations.isEmpty else { break }
                if step.technique == .pairSingleBox || step.technique == .pairSingleLine {
                    let target = step.placements[0]
                    var notes = [DigitMask](repeating: 0, count: 81)
                    for h in step.highlights where h.role == .secondary { notes[h.cell] |= Mask.bit(h.digit) }
                    let none = [DigitMask](repeating: 0, count: 81)
                    let values = board.values
                    #expect(SmartEntry.isProven(target.digit, at: target.cell, values: values, notes: notes, ruledOut: none, declined: none),
                            "\(step.explanation)")
                    #expect(!SmartEntry.isProven(target.digit, at: target.cell, values: values, notes: none, ruledOut: none, declined: none),
                            "without the pairs noted: \(step.explanation)")
                    checked += 1
                }
                board.apply(step)
            }
        }
        #expect(checked == 20)
    }
}
