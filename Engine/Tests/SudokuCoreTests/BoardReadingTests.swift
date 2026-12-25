import Testing
@testable import SudokuCore

/// What the board's cells can hold, and why not (`BoardReading`).
@Suite struct BoardReadingTests {
    static let none = [DigitMask](repeating: 0, count: 81)
    /// Cells named "r1c2 r3c4".
    static func at(_ s: String) -> [Int] {
        s.split(separator: " ").map { Geometry.cell(Int($0.dropFirst().prefix(1))! - 1, Int($0.last!.description)! - 1) }
    }
    static func notes(_ list: [(String, [Int])]) -> [DigitMask] {
        var n = none
        for (cells, digits) in list { for c in at(cells) { n[c] |= Mask.from(digits) } }
        return n
    }
    /// A board whose box 1 has two spots left for 5, r1c1 and r1c2.
    static let five = Grid("..12....." + "34....5.." + "678......" + String(repeating: ".", count: 54))!

    @Test func placedAndCrossedOut() {
        let c = Self.at("r1c4")[0], x = Self.at("r9c9")[0]
        var out = Self.none
        out[x] = Mask.bit(3)
        let r = BoardReading(values: Self.five.cells, notes: Self.none, ruledOut: out)
        #expect(r.candidates[c] == 0 && r.values[c] == 2)
        #expect(r.reason(Candidate(x, 3)) == .crossedOut)
        #expect(r.reason(Candidate(Self.at("r1c9")[0], 5)) == .placed(cell: Self.at("r2c7")[0], house: 20))
        #expect(r.reason(Candidate(x, 4)) == nil && r.candidates[x] & Mask.bit(4) != 0)
    }

    @Test func aPairCountsOnceEverySpotIsNoted() {
        let pair = Self.at("r1c1 r1c2"), beyond = Candidate(Self.at("r1c5")[0], 5)
        let half = BoardReading(values: Self.five.cells, notes: Self.notes([("r1c1", [5])]), ruledOut: Self.none)
        #expect(half.spots(5, in: 18) == pair)
        #expect(half.reason(beyond) == nil)
        let whole = BoardReading(values: Self.five.cells, notes: Self.notes([("r1c1 r1c2", [5])]), ruledOut: Self.none)
        #expect(whole.reason(beyond) == .confined(house: 18, to: 0, cells: pair))
        #expect(whole.explanation(of: [beyond]) == "Box 1's 5 is in r1c1 or r1c2, both in row 1.")
        #expect(whole.rays([beyond]) == [GuideRay(from: pair, notes: cands(pair, 5), line: 0, crossed: [beyond.cell])])
    }

    /// Why a cell can hold only what it can accounts for every digit, both of two with one reason included.
    @Test func everyDigitIsAccountedFor() {
        let grid = Grid("..12....." + "34....59." + "678......" + String(repeating: ".", count: 54))!, c = Self.at("r1c5")[0]
        var out = Self.none
        out[c] = Mask.bit(3)
        let r = BoardReading(values: grid.cells, notes: Self.notes([("r1c1 r1c2", [5, 9])]), ruledOut: out)
        #expect(r.candidates[c] == Mask.from([4, 6, 7, 8]))
        #expect(r.explanation(ofCells: [c]) == "Its row, column and box have every other digit except 3, 5, and 9. "
            + "Box 1's 5 and 9 are in r1c1 or r1c2, both in row 1. r1c5's 3 was crossed out.")
    }

    /// Reading stops at a note a pattern rules out, so nothing after it is taken for granted.
    @Test func aStaleNoteComesFirst() {
        let r = BoardReading(values: Self.five.cells, notes: Self.notes([("r1c1 r1c2 r1c5", [5])]), ruledOut: Self.none)
        let x = Candidate(Self.at("r1c5")[0], 5)
        #expect(r.stale == [x])
        #expect(r.candidates[x.cell] & Mask.bit(5) != 0, "still on the board")
        #expect(r.reason(x) == .confined(house: 18, to: 0, cells: Self.at("r1c1 r1c2")))
    }

    /// "45" written in both of row 9's cells for them holds the row's 4 and 5, across two boxes.
    @Test func aHiddenPairAcrossBoxes() {
        let b = LinePairTests.afterFirstMove, cells = [LinePairTests.r9c4, LinePairTests.r9c7]
        let r = BoardReading(values: b.values, notes: Self.notes([("r9c4 r9c7", [4, 5])]), ruledOut: Self.none)
        for c in cells { #expect(r.candidates[c] == Mask.from([4, 5])) }
        let x = Candidate(cells[0], 2)
        #expect(r.reason(x) == .subset(house: 8, cells: cells, digits: Mask.from([4, 5])))
        #expect(r.explanation(of: [x]) == "r9c4 and r9c7 hold row 9's 4 and 5.")
        // Box 8 can still have its 4 in row 8.
        #expect(r.candidates[LinePairTests.r8c4] & Mask.bit(4) != 0)
        let half = BoardReading(values: b.values, notes: Self.notes([("r9c4", [4, 5]), ("r9c7", [4])]), ruledOut: Self.none)
        #expect(half.reason(x) == nil)
    }

    /// A pattern is drawn whole, whichever digit it rules out. Its 4s alone would look like a pointing pair.
    @Test func aTripleIsDrawnWhole() {
        let grid = Grid("..8.13625" + "3.6.4.781" + "15.86.349" + "87.3....." + "....2.8.." + "....78..." + "58.1....." + ".3.68..1." + "961.....8")!
        let r = BoardReading(values: grid.cells, notes: Self.notes([("r4c3 r5c3 r6c3", [9]), ("r5c1", [4, 6]), ("r5c2", [1, 4]), ("r4c6 r5c6", [1, 6])]), ruledOut: Self.none)
        let triple = Self.at("r5c1 r5c2 r5c6"), x = Candidate(Self.at("r5c4")[0], 4)
        #expect(r.reason(x) == .subset(house: 4, cells: triple, digits: Mask.from([1, 4, 6])))
        let held = [[4, 6], [1, 4], [1, 6]]
        #expect(r.rays([x]) == [GuideRay(from: triple, notes: zip(triple, held).flatMap { c, ds in ds.map { Candidate(c, $0) } }, line: 4, crossed: [x.cell])])
    }

    /// A naked pair needs its cells' lists complete: two cells noted "45" that could hold more prove nothing.
    @Test func aNakedPairNeedsFullLists() {
        let grid = Grid("........." + "123......" + String(repeating: ".", count: 63))!
        var out = Self.none
        for c in Self.at("r1c1 r1c2") { out[c] = Mask.from([6, 7, 8, 9]) }
        let pair = Self.notes([("r1c1 r1c2", [4, 5])]), other = Candidate(Self.at("r1c8")[0], 4)
        #expect(BoardReading(values: grid.cells, notes: pair, ruledOut: Self.none).reason(other) == nil)
        #expect(BoardReading(values: grid.cells, notes: pair, ruledOut: out).reason(other) != nil)
    }

    /// Whatever the notes, the reader never rules out an answer.
    @Test func neverRulesOutAnAnswer() throws {
        var rng = SplitMix64(seed: 7)
        for b in try GuidedSolveTests.sample() {
            let solution = BruteForce.solution(b.puzzle)!
            for density in [2, 5, 9, 10] {
                let board = Board(b.puzzle)
                let notes = board.candidates.map { m in
                    Mask.from(Mask.digits(m).filter { _ in Int.random(in: 0..<10, using: &rng) < density })
                }
                let r = BoardReading(values: board.values, notes: notes, ruledOut: Self.none)
                for c in 0..<81 where board.values[c] == 0 {
                    #expect(r.candidates[c] & Mask.bit(solution[c]) != 0)
                    #expect(!r.stale.contains(Candidate(c, solution[c])))
                }
            }
        }
    }
}
