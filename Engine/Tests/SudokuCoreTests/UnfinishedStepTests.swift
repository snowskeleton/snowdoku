import Testing
@testable import SudokuCore

/// `Step.unfinished`: the part of a step the player hasn't carried out. The position is from a
/// real Medium 4 game: the player removed the Unique Rectangle's 6 from r1c8 but not from r4c8,
/// which broke the rectangle and sent the next hints up to Hard.
struct UnfinishedStepTests {
    static let values: [UInt8] = [0,8,9,0,2,4,0,0,5,0,0,5,9,1,6,2,8,0,1,0,0,8,0,5,9,0,0,5,9,8,2,0,0,0,0,0,7,1,4,6,5,8,3,2,9,2,0,0,1,4,9,7,5,8,0,0,1,0,9,0,8,0,0,8,0,0,4,6,0,5,9,0,9,0,0,0,8,0,4,3,0]
    static let notes: [DigitMask] = [36,0,0,68,0,0,33,97,0,12,76,0,0,0,0,0,0,76,0,110,102,0,68,0,0,104,108,0,0,0,0,68,68,33,41,40,0,0,0,0,0,0,0,0,0,0,36,36,0,0,0,0,0,0,44,126,0,84,0,70,0,96,98,0,70,70,0,0,71,0,0,67,0,114,98,80,0,67,0,0,99]
    static let givens = CellSet([1,2,5,8,11,14,15,18,21,28,29,30,36,41,42,43,45,48,51,52,56,63,66,67,78,79])
    static func cell(_ r: Int, _ c: Int) -> Int { (r - 1) * 9 + c - 1 }

    static var rectangle: Step {
        let base = Board(Grid(cells: values))
        let merged = (0..<81).map { notes[$0] == 0 ? base.candidates[$0] : base.candidates[$0] & notes[$0] }
        let board = Board(values: values, candidates: merged, givens: givens)
        return HumanSolver().allSteps(board, technique: .uniqueRectangle4)
            .first { Set($0.eliminations) == [Candidate(cell(1, 8), 6), Candidate(cell(4, 8), 6)] }!
    }

    func removing(_ cs: [Candidate]) -> [DigitMask] {
        var n = Self.notes
        for c in cs { n[c.cell] &= ~Mask.bit(c.digit) }
        return n
    }

    @Test func halfARectangleLeavesTheOtherHalf() {
        // The player's own removals: the rectangle's r1c8, and r3c8 (not part of it).
        let notes = removing([Candidate(Self.cell(1, 8), 6), Candidate(Self.cell(3, 8), 6)])
        let rest = Self.rectangle.unfinished(values: Self.values, notes: notes)
        #expect(rest?.eliminations == [Candidate(Self.cell(4, 8), 6)])
        #expect(rest?.technique == .uniqueRectangle4)
        let ghosts = rest?.highlights.filter { $0.role == .ghost }.map { Candidate($0.cell, $0.digit) }
        #expect(ghosts == [Candidate(Self.cell(1, 8), 6)], "the removed 6 still counts, drawn dashed")
    }

    @Test func untouchedOrFinishedIsNotUnfinished() {
        let step = Self.rectangle
        #expect(step.unfinished(values: Self.values, notes: Self.notes) == nil, "nothing done yet: an ordinary hint")
        #expect(step.unfinished(values: Self.values, notes: removing(step.eliminations)) == nil, "all done")
    }

    @Test func aFilledCellCountsAsDone() {
        var values = Self.values
        values[Self.cell(1, 8)] = 7
        let rest = Self.rectangle.unfinished(values: values, notes: Self.notes)
        #expect(rest?.eliminations == [Candidate(Self.cell(4, 8), 6)])
    }
}
