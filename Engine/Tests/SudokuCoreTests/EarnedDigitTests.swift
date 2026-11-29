import Testing
@testable import SudokuCore

@Suite struct EarnedDigitTests {
    /// An empty board with no notes.
    struct Pos {
        var values = [UInt8](repeating: 0, count: 81)
        var notes = [DigitMask](repeating: 0, count: 81)

        mutating func note(_ cells: [Int], _ digits: [Int]) {
            for c in cells { notes[c] = Mask.from(digits) }
        }
        mutating func remove(_ d: Int, at c: Int) { notes[c] &= ~Mask.bit(d) }
        func earned(_ d: Int, at c: Int) -> Bool {
            EarnedDigit.isEarned(d, at: c, values: values, notes: notes)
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

    @Test func aLoneNoteIsEarnedEvenIfItNeverHadCompany() {
        var p = Pos()
        p.note([40], [3])
        #expect(p.earned(3, at: 40))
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
        p.note([40], [3])
        p.values[40] = 2
        #expect(!p.earned(3, at: 40))
    }

    // MARK: Hidden singles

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

    @Test func aLoneNoteThatIsTheHousesOnlyCopyIsEarned() {
        var p = Pos()
        p.note(Self.row0, [1, 2])
        p.note([4], [5])
        #expect(p.earned(5, at: 4))
    }

    @Test func aHouseWithAnUnnotedEmptyCellIsNotWorkedOut() {
        var p = Pos()
        p.note(Self.row0.filter { $0 != 7 }, [1, 2])
        p.note([4], [1, 5])
        #expect(!p.earned(5, at: 4))
    }

    @Test func placedCellsDontNeedNotes() {
        var p = Pos()
        p.values[0] = 9; p.values[1] = 8; p.values[2] = 7
        p.note(Array(3..<9), [1, 2])
        p.note([4], [1, 5])
        #expect(p.earned(5, at: 4))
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
        // Two 5s in the row: removing one leaves the other the row's only 5, but that's earned
        // only when the player taps it, never as a side effect of the removal.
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
