import Foundation
import Testing
@testable import SudokuCore

/// Smart Entry's rule (`SmartEntry.isProven`): a digit goes in when everything else is crossed
/// out, by the board or by the player's own eliminations. How a game keeps those eliminations
/// (`Journal.ruledOut`, `declined`) is tested in `JournalTests`.
@Suite struct SmartEntryTests {
    /// An empty board. `ruledOut` follows the notes the way the journal keeps it: a note the
    /// player removes is ruled out, adding it back un-rules it, and a placed digit clears its cell.
    struct Pos {
        var values = [UInt8](repeating: 0, count: 81)
        var notes = [DigitMask](repeating: 0, count: 81)
        var ruledOut = [DigitMask](repeating: 0, count: 81)
        var declined = [DigitMask](repeating: 0, count: 81)

        mutating func note(_ cells: [Int], _ digits: [Int]) {
            for c in cells { notes[c] |= Mask.from(digits); ruledOut[c] &= ~Mask.from(digits) }
        }
        mutating func remove(_ d: Int, at cells: [Int]) {
            for c in cells where notes[c] & Mask.bit(d) != 0 { notes[c] &= ~Mask.bit(d); ruledOut[c] |= Mask.bit(d) }
        }
        mutating func place(_ d: Int, at c: Int) { values[c] = UInt8(d); notes[c] = 0; ruledOut[c] = 0; declined[c] = 0 }

        func proven(_ d: Int, at c: Int, logic: SmartEntry.Logic = .all) -> Bool {
            SmartEntry.isProven(d, at: c, values: values, notes: notes, ruledOut: ruledOut, declined: declined, logic: logic)
        }
    }

    static let row0 = Array(0..<9)
    static let box0 = [0, 1, 2, 9, 10, 11, 18, 19, 20]

    /// r5c5 with 1 2 4 5 6 7 9 placed around it: only 3 and 8 can go there.
    static func threeOrEight() -> Pos {
        var p = Pos()
        for (d, peer) in zip([1, 2, 4, 5, 6, 7, 9], [36, 37, 38, 4, 13, 22, 30]) { p.place(d, at: peer) }
        return p
    }

    // MARK: The cell

    @Test func theLastNoteAfterRulingOutTheOtherIsProven() {
        var p = Self.threeOrEight()
        p.note([40], [3, 8])
        #expect(!p.proven(3, at: 40), "8 could still go there")
        p.remove(8, at: [40])
        #expect(p.proven(3, at: 40))
    }

    @Test func aDigitNeverNotedIsntRuledOut() {
        // A cell at a time, or a digit at a time: a single note, with other digits still open.
        var p = Pos()
        p.note([40], [3])
        #expect(!p.proven(3, at: 40))
        p.note([40], [8]); p.remove(8, at: [40])
        #expect(!p.proven(3, at: 40), "taking out one other note leaves 1, 2, 4 … open")
    }

    @Test func theBoardAloneProvesANakedSingleEvenWithoutANote() {
        var p = Pos()
        for (d, peer) in zip([1, 2, 4, 5, 6, 7, 8, 9], [36, 37, 38, 4, 13, 22, 30, 50]) { p.place(d, at: peer) }
        #expect(p.proven(3, at: 40))
        #expect(!p.proven(9, at: 40))
    }

    @Test func addingANoteBackUnrulesIt() {
        var p = Self.threeOrEight()
        p.note([40], [3, 8]); p.remove(8, at: [40])
        p.note([40], [8])
        #expect(!p.proven(3, at: 40))
    }

    // MARK: A house

    @Test func theLastPlaceInABoxWhenEveryOtherCellWasRuledOut() {
        // A digit at a time: 2s noted everywhere in box 1, then taken out of all but r1c1.
        var p = Pos()
        p.note(Self.box0, [2])
        p.remove(2, at: Self.box0.filter { $0 != 10 && $0 != 0 })
        #expect(!p.proven(2, at: 0), "r2c2 still has its 2")
        p.remove(2, at: [10])
        #expect(p.proven(2, at: 0))
    }

    @Test func aCellNeverNotedBlocksTheHouse() {
        // A cell at a time: r1c1 and r2c2 noted, one 2 ruled out; the rest of box 1 not noted yet.
        var p = Pos()
        p.note([0, 10], [2, 4])
        p.remove(2, at: [10])
        #expect(!p.proven(2, at: 0))
    }

    @Test func otherDigitsNotesDontCountForThisOne() {
        // A digit at a time, halfway: row 1 has 1s and 2s noted, and the first 5.
        var p = Pos()
        p.note(Self.row0, [1, 2])
        p.note([4], [5])
        #expect(!p.proven(5, at: 4))
    }

    @Test func crossHatchingProvesAHiddenSingleWithoutNotes() {
        var p = Pos()
        for c in [13, 26, 55, 38] { p.place(2, at: c) }
        #expect(p.proven(2, at: 0))
        #expect(!p.proven(2, at: 2), "r1c3 sees the 2 in column 3")
        p.values[38] = 0
        #expect(!p.proven(2, at: 0), "r1c3 could hold the 2")
        p.note([2], [7]); p.remove(7, at: [2])
        #expect(!p.proven(2, at: 0), "ruling out a 7 says nothing about the 2")
        p.note([2], [2]); p.remove(2, at: [2])
        #expect(!p.proven(2, at: 0), "r1c1 has no 2 noted: only the board counts")
        p.note([0], [2])
        #expect(p.proven(2, at: 0), "noted: the player's elimination in r1c3 counts")
    }

    @Test func withoutEliminationsOnlyTheBoardCounts() {
        var p = Self.threeOrEight()
        p.note([40], [3, 8]); p.remove(8, at: [40])
        #expect(!p.proven(3, at: 40, logic: [.pointingAndClaiming, .nakedPairs]))
        #expect(p.proven(3, at: 40, logic: [.eliminations]))
    }

    @Test func anUnnotedDigitCountsOnlyTheBoard() {
        // The player's eliminations prove a 3 in r5c5 only once they've noted it there.
        var p = Self.threeOrEight()
        p.note([40], [8]); p.remove(8, at: [40])
        #expect(!p.proven(3, at: 40), "8 was ruled out, but the 3 isn't noted")
        p.note([40], [3])
        #expect(p.proven(3, at: 40))
    }

    @Test func aHiddenSingleInAColumnOfAPlayersGame() {
        // A player's Medium game: column 6's only place for a 7 is r2c6 (noted 2 7 9), since r3c6
        // and r4c6 (noted 2 9) see the 7s at r3c8 and r4c3.
        let rows = ["072345061", "641800053", "305610074", "037150486", "004068310",
                    "168403520", "003001648", "006534092", "409086035"]
        var p = Pos()
        for (i, ch) in rows.joined().enumerated() where ch != "0" { p.values[i] = UInt8(String(ch))! }
        for (cell, digits) in [(0, [8, 9]), (6, [8, 9]), (13, [2, 7, 9]), (14, [2, 7, 9]), (15, [2, 9]),
                               (19, [8, 9]), (23, [2, 9]), (24, [2, 8, 9]), (27, [2, 9]), (32, [2, 9]),
                               (36, [2, 5, 9]), (37, [5, 9]), (39, [2, 7, 9]), (44, [7, 9]), (49, [7, 9]),
                               (53, [7, 9]), (54, [5, 7]), (55, [2, 5]), (57, [2, 7, 9]), (58, [2, 7, 9]),
                               (63, [7, 8]), (64, [1, 8]), (69, [1, 7]), (73, [1, 2]), (75, [2, 7]), (78, [1, 7])] {
            p.note([cell], digits)
        }
        #expect(p.proven(7, at: 14))
    }

    @Test func aFullHouse() {
        var p = Pos()
        for (i, c) in Self.row0.dropLast().enumerated() { p.place(i + 1, at: c) }
        #expect(p.proven(9, at: 8))
    }

    // MARK: Pointing and claiming

    @Test func pointingCountsOnceNoted() {
        // Box 1's 1s can only be in row 1 (r3c9's 1 clears row 3, and row 2 there is full), so
        // they point the 1 out of the rest of row 1, but only once the player has noted them.
        var p = Pos()
        for (d, c) in [(1, 26), (2, 9), (3, 10), (4, 11)] { p.place(d, at: c) }
        func r1c5HasA1(_ logic: SmartEntry.Logic = .all) -> Bool {
            SmartEntry.boardCandidates(p.values, notes: p.notes, logic: logic)[4] & Mask.bit(1) != 0
        }
        #expect(SmartEntry.boardCandidates(p.values)[4] & Mask.bit(1) == 0, "on the board")
        #expect(r1c5HasA1(), "the player hasn't noted box 1's 1s")
        p.note([0, 1], [1])
        #expect(r1c5HasA1(), "r1c3's 1 isn't noted")
        p.note([2], [1])
        #expect(!r1c5HasA1())
        #expect(r1c5HasA1([.eliminations]), "pointing turned off")
        p.note([19], [1])
        #expect(r1c5HasA1(), "a 1 noted in r3c2, where the board rules it out, isn't the pattern")
    }

    @Test func aPointingThePlayerHasntNotedDoesntCount() {
        // A player's game: box 4's 2s can only be in r4c1 or r5c1, which points the 2 out of r2c1.
        // That leaves r2c3 as box 1's only place for it, once the player has noted the pointing.
        // (Column 3 has r2c3 as its only 2 anyway, so r2c3 is checked against the box alone.)
        let g = "004005020000140000037002840009000068001008034870060002020010489000820600010000200"
        var p = Pos()
        for (i, ch) in g.enumerated() where ch != "0" { p.values[i] = UInt8(String(ch))! }
        let (r2c1, r4c1, r5c1) = (9, 27, 36)
        func r2c1HasA2() -> Bool { SmartEntry.boardCandidates(p.values, notes: p.notes)[r2c1] & Mask.bit(2) != 0 }
        #expect(r2c1HasA2(), "the pointing isn't noted")
        p.note([r4c1], [2])
        #expect(r2c1HasA2(), "noted in one of its cells only")
        p.note([r5c1], [2])
        #expect(!r2c1HasA2())
    }

    @Test func claimingCountsOnceNoted() {
        // Row 1's 1 has to be in box 1 (r1c4-9 hold 4 … 9), which claims it out of the box's rows 2
        // and 3, once the player has noted row 1's 1s.
        var p = Pos()
        for (d, c) in zip(4...9, 3...8) { p.place(d, at: c) }
        let rest = [9, 10, 11, 18, 19, 20]
        #expect(rest.allSatisfy { SmartEntry.boardCandidates(p.values)[$0] & Mask.bit(1) == 0 }, "on the board")
        #expect(rest.allSatisfy { SmartEntry.boardCandidates(p.values, notes: p.notes)[$0] & Mask.bit(1) != 0 })
        p.note([0, 1, 2], [1])
        let candidates = SmartEntry.boardCandidates(p.values, notes: p.notes)
        #expect(rest.allSatisfy { candidates[$0] & Mask.bit(1) == 0 })
        #expect(candidates[0] & Mask.bit(1) != 0)
    }

    // MARK: Naked pairs

    /// A player's Medium game: box 8's r7c4 and r9c4 can only be 1 or 4 (by the placed digits), so
    /// that pair takes the 1 and 4 from r8c6, which leaves only the 7.
    static func playersPairGame() -> Pos {
        let rows = ["039216000", "008943002", "642875319", "016080000", "090600020",
                    "003700601", "300060000", "900530206", "060008000"]
        var p = Pos()
        for (i, ch) in rows.joined().enumerated() where ch != "0" { p.values[i] = UInt8(String(ch))! }
        return p
    }

    @Test func aNakedPairCountsOnceNoted() {
        var p = Self.playersPairGame()
        let (r7c4, r8c6, r9c4) = (6 * 9 + 3, 7 * 9 + 5, 8 * 9 + 3)
        #expect(SmartEntry.boardCandidates(p.values, logic: [])[r8c6] == Mask.from([1, 4, 7]))
        #expect(SmartEntry.boardCandidates(p.values)[r8c6] == Mask.bit(7), "the pair is on the board")
        #expect(!p.proven(7, at: r8c6), "but the player hasn't noted it")
        p.note([r7c4], [1, 4])
        #expect(!p.proven(7, at: r8c6), "noted in one cell only")
        p.note([r9c4], [1, 4, 6])
        #expect(!p.proven(7, at: r8c6), "r9c4's notes aren't just the pair")
        p.remove(6, at: [r9c4])
        #expect(p.proven(7, at: r8c6))
        #expect(!p.proven(7, at: r8c6, logic: [.eliminations, .pointingAndClaiming]), "pairs turned off")
    }

    @Test func aNakedPairInALine() {
        // Row 1 has 4 … 8 placed. r1c1 and r1c2 can only be 1 or 2 (3 and 9 are in their box), so
        // r1c9, which sees a 3 in column 9, can't be 1 or 2 either: it's the 9.
        var p = Pos()
        for (d, c) in zip(4...8, 2...6) { p.place(d, at: c) }
        p.place(3, at: 11); p.place(9, at: 20); p.place(3, at: 44)
        p.note([0, 1], [1, 2])
        #expect(!p.proven(9, at: 8, logic: [.eliminations, .pointingAndClaiming]))
        #expect(p.proven(9, at: 8))
    }

    @Test func aPairThePlayerHasntNotedDoesntCount() {
        // A player's Medium 2 game (the report behind noted-only pairs). Box 3's 3s are all in
        // column 8, which points the 3 out of r4c8; r4c8 and r4c9 are then a naked 5 6 pair in row
        // 4, which takes the 5 from r4c7 and leaves the 3. Sound, but the player had no notes in
        // r4c8 or r4c9, so a press on 3 in r4c7 only notes it until they do.
        let g = "..3548...5.....1.......16...798......32...4.1........23...5........64..32..3.7.48"
        var p = Pos()
        for (i, ch) in g.enumerated() where ch != "." { p.values[i] = UInt8(String(ch))! }
        p.note([0, 1], [1]); p.note([31, 32], [2]); p.note([60, 69], [2]); p.note([61, 70], [1])
        let (r4c7, r4c8, r4c9) = (3 * 9 + 6, 3 * 9 + 7, 3 * 9 + 8)
        p.note([r4c7], [3])
        let box3Threes = Geometry.houses[20].filter { SmartEntry.boardCandidates(p.values, logic: [])[$0] & Mask.bit(3) != 0 }
        p.note(box3Threes, [3])   // the pointing, noted
        #expect(SmartEntry.boardCandidates(p.values)[r4c7] == Mask.bit(3), "the pair is on the board")
        #expect(!p.proven(3, at: r4c7))
        p.note([r4c8, r4c9], [5, 6])
        #expect(p.proven(3, at: r4c7))
        #expect(!p.proven(3, at: r4c7, logic: [.eliminations, .pointingAndClaiming]))
    }

    // MARK: Hidden pairs

    @Test func aHiddenPairCountsOnceNoted() {
        // A player's Hard game: in box 8 the 3 and the 4 can only go in r9c4 and r9c5, so r9c4
        // can't be the 5, which leaves r8c6 as the box's only place for it.
        let rows = ["048000000", "300204090", "002050000", "009000300", "000003010",
                    "200069070", "500610020", "126890000", "097002001"]
        var p = Pos()
        for (i, ch) in rows.joined().enumerated() where ch != "0" { p.values[i] = UInt8(String(ch))! }
        let (r8c6, r9c4) = (7 * 9 + 5, 8 * 9 + 3)
        #expect(SmartEntry.boardCandidates(p.values, logic: [])[r9c4] & Mask.bit(5) != 0)
        #expect(SmartEntry.boardCandidates(p.values)[r9c4] == Mask.from([3, 4]))
        #expect(!p.proven(5, at: r8c6), "the player hasn't noted the pair")
        let r9c5 = r9c4 + 1
        p.note([r9c4, r9c5], [3, 4, 5])
        #expect(p.proven(5, at: r8c6), "3 and 4 noted in both cells, other notes there or not")
        p.note([6 * 9 + 5, 8 * 9], [4])
        #expect(!p.proven(5, at: r8c6), "a 4 noted in r7c6 and r9c1 hides the pair in box 8 and in row 9")
        p.remove(4, at: [6 * 9 + 5])
        #expect(p.proven(5, at: r8c6))
        #expect(!p.proven(5, at: r8c6, logic: [.eliminations, .pointingAndClaiming, .nakedPairs]), "hidden pairs turned off")
    }

    @Test func theBoardsEliminationsNeverRemoveTheAnswerMidSolve() throws {
        // Every 25th bank puzzle, part-solved from its solution in a seeded order.
        let url = URL(filePath: #filePath).deletingLastPathComponent()
            .appending(path: "../../../App/Resources/Puzzles.tsv").standardized
        let bank = BankedPuzzle.parse(try String(contentsOf: url, encoding: .utf8))
        var rng = SplitMix64(seed: 7)
        for b in stride(from: 0, to: bank.count, by: 25).map({ bank[$0] }) {
            guard case .unique(let solution) = BruteForce.analyze(b.puzzle) else { Issue.record("not unique"); continue }
            var values = b.puzzle.cells
            let empty = (0..<81).filter { values[$0] == 0 }.shuffled(using: &rng)
            for (n, c) in empty.enumerated() {
                if n % 6 == 0 {
                    let cand = SmartEntry.boardCandidates(values)
                    for x in 0..<81 where values[x] == 0 && cand[x] & Mask.bit(Int(solution.cells[x])) == 0 {
                        Issue.record("removed the answer at \(x) in \(b.puzzle)"); return
                    }
                }
                values[c] = solution.cells[c]
            }
        }
    }

    @Test func theBoardsEliminationsNeverRemoveTheAnswer() {
        for s in ["530070000600195000098000060800060003400803001700020006060000280000419005000080079",
                  "001000400009703000000002085010400760803050004000007000000030200000000639002000001"] {
            let grid = Grid(s)!
            guard case .unique(let solution) = BruteForce.analyze(grid) else { Issue.record("not unique"); continue }
            let candidates = SmartEntry.boardCandidates(grid.cells)
            for c in 0..<81 where grid.cells[c] == 0 {
                #expect(candidates[c] & Mask.bit(Int(solution.cells[c])) != 0)
            }
        }
    }

    // MARK: Never

    @Test func aDigitThatClashesIsNeverProven() {
        var p = Self.threeOrEight()
        p.note([40], [3, 8]); p.remove(8, at: [40])
        p.place(3, at: 44)
        #expect(!p.proven(3, at: 40))
    }

    @Test func aFilledCellIsNeverProven() {
        var p = Self.threeOrEight()
        p.place(3, at: 40)
        #expect(!p.proven(3, at: 40))
    }

    @Test func aDeclinedDigitIsntProvenThere() {
        var p = Self.threeOrEight()
        p.note([40], [3, 8]); p.remove(8, at: [40])
        p.declined[40] = Mask.bit(3)
        #expect(!p.proven(3, at: 40))
    }

    @Test func itReadsTheEliminationsNotTheSolution() {
        // Wrong eliminations prove a wrong digit, as typing it would enter it.
        var p = Pos()
        p.note(Self.row0, [6])
        p.remove(6, at: Self.row0.filter { $0 != 3 })
        #expect(p.proven(6, at: 3))
    }
}
