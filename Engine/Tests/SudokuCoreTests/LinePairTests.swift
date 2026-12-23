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
    }

    /// The hint's drawing for a hidden pair crosses every other cell of the row off for each of its
    /// digits, from the placed copies that rule them out.
    @Test func hiddenPairDrawingCrossesTheRow() throws {
        let b = Self.afterFirstMove
        var out = StepCollector(findAll: true)
        HiddenSubset(size: 2).find(b, &out)
        let step = try #require(out.steps.first { $0.houses == [8] })
        let none = [DigitMask](repeating: 0, count: 81)
        let d = try #require(GuideDrawing(step, values: b.values, notes: none))
        let others = Set(Geometry.houses[8].filter { b.values[$0] == 0 && $0 != Self.r9c4 && $0 != Self.r9c7 })
        for digit in [4, 5] {
            let rays = d.rays.filter { $0.digits == [digit] }
            #expect(Set(rays.flatMap(\.crossed)) == others, "\(digit)")
            #expect(rays.allSatisfy { $0.from.count == 1 && b.values[$0.from[0]] == UInt8(digit) })
        }
    }
}
