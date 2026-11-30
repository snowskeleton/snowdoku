import Testing
@testable import SudokuCore

@Suite struct EarnedDigitTests {
    /// An empty board with no notes. `everNoted` follows `notes` the way the app's does: a note
    /// stays in it after it's removed, until the cell gets a digit.
    struct Pos {
        var values = [UInt8](repeating: 0, count: 81)
        var notes = [DigitMask](repeating: 0, count: 81)
        var everNoted = [DigitMask](repeating: 0, count: 81)

        mutating func note(_ cells: [Int], _ digits: [Int]) {
            for c in cells { notes[c] = Mask.from(digits); everNoted[c] |= notes[c] }
        }
        mutating func add(_ d: Int, at c: Int) { notes[c] |= Mask.bit(d); everNoted[c] |= Mask.bit(d) }
        mutating func remove(_ d: Int, at c: Int) { notes[c] &= ~Mask.bit(d) }
        mutating func place(_ d: Int, at c: Int) { values[c] = UInt8(d); notes[c] = 0; everNoted[c] = 0 }
        func earned(_ d: Int, at c: Int) -> Bool {
            EarnedDigit.isEarned(d, at: c, values: values, notes: notes, everNoted: everNoted)
        }
    }

    static let row0 = Array(0..<9)
    static let col0 = (0..<9).map { $0 * 9 }
    static let box0 = [0, 1, 2, 9, 10, 11, 18, 19, 20]

    // MARK: Naked singles

    @Test func theLastNoteLeftAfterRemovingOthersIsEarned() {
        var p = Pos()
        p.note([40], [3, 8])
        p.remove(8, at: 40)
        #expect(p.earned(3, at: 40))
    }

    @Test func aCellThatOnlyEverHadOneNoteProvesNothing() {
        // One digit at a time across the board: every cell has a single note for a while.
        var p = Pos()
        p.note([40], [3])
        #expect(!p.earned(3, at: 40))
    }

    @Test func aSingleNoteWithEveryOtherDigitPlacedAroundItIsEarned() {
        // Fill (or a drill's candidates) gives a cell its one candidate: nothing was ever removed
        // from it, but the board shows every other digit in its row, column or box.
        var p = Pos()
        for (d, peer) in zip([1, 2, 4, 5, 6, 7, 8, 9], [36, 37, 38, 4, 13, 22, 30, 50]) { p.values[peer] = UInt8(d) }
        p.note([40], [3])
        #expect(p.earned(3, at: 40))
    }

    @Test func aSingleNoteWithADigitStillOpenIsNotEarned() {
        var p = Pos()
        for (d, peer) in zip([1, 2, 4, 5, 6, 7, 8], [36, 37, 38, 4, 13, 22, 30]) { p.values[peer] = UInt8(d) }
        p.note([40], [3])
        #expect(!p.earned(3, at: 40), "9 could still go there")
    }

    @Test func aNoteWithOthersBesideItIsNotANakedSingle() {
        var p = Pos()
        p.note([40], [3, 8])
        #expect(!p.earned(3, at: 40))
        #expect(!p.earned(8, at: 40))
    }

    @Test func aDigitTheCellDoesntNoteIsNeverEarned() {
        var p = Pos()
        p.note([40], [3, 8])
        p.remove(8, at: 40)
        #expect(!p.earned(8, at: 40))
        #expect(!p.earned(5, at: 40))
    }

    @Test func aNakedSingleThatClashesWithAPlacedDigitIsNotEarned() {
        var p = Pos()
        p.note([40], [3, 8])
        p.remove(8, at: 40)
        p.values[44] = 3   // same row
        #expect(!p.earned(3, at: 40))
    }

    @Test func aFilledCellIsNeverEarned() {
        var p = Pos()
        p.note([40], [3, 8])
        p.remove(8, at: 40)
        p.values[40] = 2
        #expect(!p.earned(3, at: 40))
    }

    // MARK: Last in a house, fully noted

    @Test func theOnlyCopyInAFullyNotedRowIsEarned() {
        var p = Pos()
        p.note(Self.row0, [1, 2])
        p.note([4], [1, 2, 5])
        #expect(p.earned(5, at: 4))
    }

    @Test func theOnlyCopyInAFullyNotedColumnIsEarned() {
        var p = Pos()
        p.note(Self.col0, [1, 2])
        p.note([36], [1, 5])
        #expect(p.earned(5, at: 36))
    }

    @Test func theOnlyCopyInAFullyNotedBoxIsEarned() {
        var p = Pos()
        p.note(Self.box0, [1, 2])
        p.note([10], [2, 7])
        #expect(p.earned(7, at: 10))
    }

    @Test func placedCellsDontNeedNotes() {
        var p = Pos()
        p.values[0] = 9; p.values[1] = 8; p.values[2] = 7
        p.note(Array(3..<9), [1, 2])
        p.note([4], [1, 5])
        #expect(p.earned(5, at: 4))
    }

    // MARK: Last in a house, one digit at a time

    @Test func theLastOfADigitsNotesInABoxIsEarned() {
        // Only 2s noted: two in box 1. Removing one leaves the other the last 2 there.
        var p = Pos()
        p.note([0, 10], [2])
        #expect(!p.earned(2, at: 0), "two 2s in the box: the penultimate isn't earned")
        #expect(!p.earned(2, at: 10))
        p.remove(2, at: 10)
        #expect(p.earned(2, at: 0))
    }

    @Test func aDigitPlacedInARivalCellLeavesNoTrace() {
        // A placed cell forgets its notes, so it doesn't show the box was worked out.
        var p = Pos()
        p.note([0, 10], [2])
        p.place(6, at: 10)
        #expect(!p.earned(2, at: 0))
    }

    @Test func aNoteClearedByAPlacedDigitCounts() {
        // r2c3 used to note 2 (the player or a placed digit took it out): r1c1 is box 1's last 2.
        var p = Pos()
        p.note([0, 11], [2])
        p.remove(2, at: 11)
        #expect(p.earned(2, at: 0))
    }

    @Test func aFirstNoteInAnUnnotedHouseIsNotTheLastOne() {
        var p = Pos()
        p.note([4], [5])
        #expect(!p.earned(5, at: 4))
        p.note([4], [1, 5])   // cell by cell, the first cell noted
        #expect(!p.earned(5, at: 4))
    }

    @Test func aBoxWhoseOtherCellsAllSeeTheDigitIsEarned() {
        // One digit at a time: the only 2 noted in box 1, where every other cell sees a placed 2
        // (cross-hatching). It's the first 2 noted there, but the board proves it.
        var p = Pos()
        p.values[13] = 2   // r2c5: row 2
        p.values[26] = 2   // r3c9: row 3
        p.values[46] = 2   // r6c2: column 2
        p.values[38] = 2   // r5c3: column 3
        p.note([0], [2])
        #expect(p.earned(2, at: 0))
    }

    @Test func aBoxWithAnUnaccountedCellIsNotDone() {
        var p = Pos()
        p.values[13] = 2; p.values[26] = 2; p.values[46] = 2   // r1c3 sees no 2
        p.note([0], [2])
        #expect(!p.earned(2, at: 0))
        p.note([2], [7])   // noting r1c3 without a 2 rules it out
        #expect(p.earned(2, at: 0))
    }

    @Test func forcedByThePlacedDigitsAlone() {
        var p = Pos()
        // Cross-hatched box (as in aBoxWhoseOtherCellsAllSeeTheDigitIsEarned).
        for c in [13, 26, 46, 38] { p.values[c] = 2 }
        #expect(EarnedDigit.isForced(2, at: 0, values: p.values))
        #expect(!EarnedDigit.isForced(2, at: 2, values: p.values), "r1c3 sees the 2 in column 3")
        p.values[38] = 0
        #expect(!EarnedDigit.isForced(2, at: 0, values: p.values), "r1c3 could hold the 2")
        // Naked single: every other digit among the peers.
        var q = Pos()
        for (d, peer) in zip([1, 2, 4, 5, 6, 7, 8, 9], [36, 37, 38, 4, 13, 22, 30, 50]) { q.values[peer] = UInt8(d) }
        #expect(EarnedDigit.isForced(3, at: 40, values: q.values))
        #expect(!EarnedDigit.isForced(9, at: 40, values: q.values))
    }

    @Test func aRemovedRivalElsewhereDoesntCount() {
        // A 5 removed from r2c1 says nothing about row 1.
        var p = Pos()
        p.note([9], [5]); p.remove(5, at: 9)
        p.note([3], [5])
        // r2c1 and r1c4 share no house.
        #expect(!p.earned(5, at: 3))
    }

    @Test func aSecondCopyInTheHouseMeansNoSingle() {
        var p = Pos()
        p.note(Self.row0, [1, 5])
        #expect(!p.earned(5, at: 4))
    }

    @Test func aHiddenSingleThatClashesElsewhereIsNotEarned() {
        var p = Pos()
        p.note(Self.row0, [1, 2])
        p.note([4], [1, 5])
        p.values[40] = 5   // column 5 already has a 5
        #expect(!p.earned(5, at: 4))
    }

    @Test func onlyTheTappedCellIsEverEarned() {
        var p = Pos()
        p.note(Self.row0, [1, 2])
        p.note([0, 6], [1, 5])
        #expect(!p.earned(5, at: 6))
        p.remove(5, at: 0)
        #expect(p.earned(5, at: 6))
        #expect(!p.earned(5, at: 0))
    }

    @Test func itReadsTheNotesNotTheSolution() {
        // There's no solution involved: wrong notes earn a wrong digit, as typing it would.
        var p = Pos()
        p.note([40], [1, 9])
        p.remove(1, at: 40)
        #expect(p.earned(9, at: 40))
    }
}
