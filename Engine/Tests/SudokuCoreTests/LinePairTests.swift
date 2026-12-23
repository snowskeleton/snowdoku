import Testing
@testable import SudokuCore

/// Hidden pairs and triples the way a Snyder player finds them: in a row or column, often across
/// two boxes, from the placed digits and box marks, without full notes.
@Suite struct LinePairTests {
    /// A medium puzzle whose row 9 has a hidden 4/5 pair across boxes 8 and 9, after the first move
    /// (3 at r2c7).
    static let puzzle = Grid(".7.3....9........4....5.6.2.1...9...8...4...5...7...3.5.4.8....2........7....6.9.")!
    static let r9c4 = Geometry.cell(8, 3), r9c7 = Geometry.cell(8, 6), r8c4 = Geometry.cell(7, 3)

    static var afterFirstMove: Board {
        var b = Board(puzzle)
        b.place(Geometry.cell(1, 6), 3)
        return b
    }

    /// The row's lock places the 2 the pair leaves: a Pair Single, before any hidden pair.
    @Test func linePairLeadsToASingle() throws {
        let step = try #require(HumanSolver().nextStep(Self.afterFirstMove))
        #expect(step.technique == .pairSingleLine)
        #expect(step.placements == [Candidate(Geometry.cell(8, 4), 2)])
        #expect(step.explanation.hasPrefix("r9c4 and r9c7 hold row 9's 4 and 5."), "\(step.explanation)")
        let pair = step.highlights.filter { $0.role == .secondary }
        #expect(Set(pair.map(\.cell)) == [Self.r9c4, Self.r9c7])
    }

    /// Snyder order looks for the hidden subset before the naked one of the same size; full notes
    /// the other way round.
    @Test func hiddenBeforeNaked() {
        let snyder = HumanSolver.allStrategies.map(\.technique)
        let full = HumanSolver.fullNotesStrategies.map(\.technique)
        #expect(snyder.firstIndex(of: .hiddenPair)! < snyder.firstIndex(of: .nakedPair)!)
        #expect(snyder.firstIndex(of: .hiddenTriple)! < snyder.firstIndex(of: .nakedTriple)!)
        #expect(full.firstIndex(of: .nakedPair)! < full.firstIndex(of: .hiddenPair)!)
        #expect(SolvingMethod.snyderToolkit.contains(.hiddenTriple))
    }

    /// "45" written in both cells is a lock for the row, not box 8's marks for a 4 and a 5.
    @Test func writtenLinePairIsALock() throws {
        let b = Self.afterFirstMove
        var notes = [DigitMask](repeating: 0, count: 81)
        notes[Self.r9c4] = Mask.from([4, 5]); notes[Self.r9c7] = Mask.from([4, 5])
        let cand = HintEngine.snyderCandidates(values: b.values, notes: notes, ruledOut: nil)
        #expect(cand[Self.r9c4] == Mask.from([4, 5]) && cand[Self.r9c7] == Mask.from([4, 5]))
        for c in Geometry.houses[8] where b.values[c] == 0 && c != Self.r9c4 && c != Self.r9c7 {
            #expect(cand[c] & Mask.from([4, 5]) == 0, "\(Geometry.cellName(c))")
        }
        // Box 8 can still have its 4 in row 8.
        #expect(cand[Self.r8c4] & Mask.bit(4) != 0)
        let solution = try #require(BruteForce.solution(Self.puzzle))
        #expect(HintEngine.snyderMissing(values: b.values, notes: notes, ruledOut: nil, solution: solution).isEmpty)
    }

    /// Box marks that happen to line up in a row aren't a lock: another 4 noted in box 8 makes
    /// the 4s marks.
    @Test func marksThatLineUpAreNotALock() {
        let b = Self.afterFirstMove
        var notes = [DigitMask](repeating: 0, count: 81)
        notes[Self.r9c4] = Mask.from([4, 5]); notes[Self.r9c7] = Mask.from([4, 5])
        notes[Self.r8c4] = Mask.bit(4)
        #expect(!HintEngine.notedSubsets(values: b.values, notes: notes).contains { $0.house == 8 })
    }

    /// A hidden pair's hint, applied by a Snyder player, writes the pair, which reads back as a lock.
    @Test func appliedHiddenPairWritesThePair() throws {
        let b = Self.afterFirstMove
        var out = StepCollector(findAll: true)
        HiddenSubset(size: 2).find(b, &out)
        let step = try #require(out.steps.first { $0.houses == [8] })
        let notes = [DigitMask](repeating: 0, count: 81)
        let add = HintEngine.snyderMarks(for: step, values: b.values, notes: notes, ruledOut: nil)
        #expect(Set(add) == [Candidate(Self.r9c4, 4), Candidate(Self.r9c4, 5), Candidate(Self.r9c7, 4), Candidate(Self.r9c7, 5)])
        var written = notes
        for c in add { written[c.cell] |= Mask.bit(c.digit) }
        #expect(HintEngine.notedSubsets(values: b.values, notes: written).contains { $0.house == 8 && $0.cells == [Self.r9c4, Self.r9c7] })
    }

    /// The hint's drawing for a hidden pair crosses every other cell of the row off for each of its
    /// digits, from the placed copies that rule them out.
    @Test func hiddenPairDrawingCrossesTheRow() throws {
        let b = Self.afterFirstMove
        var out = StepCollector(findAll: true)
        HiddenSubset(size: 2).find(b, &out)
        let step = try #require(out.steps.first { $0.houses == [8] })
        let none = [DigitMask](repeating: 0, count: 81)
        let d = try #require(GuideDrawing(step, values: b.values, notes: none, ruledOut: none))
        let others = Set(Geometry.houses[8].filter { b.values[$0] == 0 && $0 != Self.r9c4 && $0 != Self.r9c7 })
        for digit in [4, 5] {
            let rays = d.rays.filter { $0.digits == [digit] }
            #expect(Set(rays.flatMap(\.crossed)) == others, "\(digit)")
            #expect(rays.allSatisfy { $0.from.count == 1 && b.values[$0.from[0]] == UInt8(digit) })
        }
    }
}
