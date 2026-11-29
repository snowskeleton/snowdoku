import Testing
@testable import SudokuCore

@Suite struct EarnedDigitTests {
    /// An empty board with no notes, and a way to toggle one note and ask what it earned.
    struct Pos {
        var values = [UInt8](repeating: 0, count: 81)
        var notes = [DigitMask](repeating: 0, count: 81)

        mutating func note(_ cells: [Int], _ digits: [Int]) { for c in cells { notes[c] = Mask.from(digits) } }
        mutating func toggle(_ d: Int, at c: Int) -> Candidate? {
            let before = notes[c]
            notes[c] ^= Mask.bit(d)
            return EarnedDigit.find(values: values, notes: notes, cell: c, digit: d, before: before)
        }
    }

    static let row0 = Array(0..<9)
    static let col0 = (0..<9).map { $0 * 9 }
    static let box0 = [0, 1, 2, 9, 10, 11, 18, 19, 20]

    // MARK: Naked singles

    @Test func removingDownToOneNoteFillsIt() {
        var p = Pos()
        p.note([40], [3, 8])
        #expect(p.toggle(8, at: 40) == Candidate(40, 3))
    }

    @Test func removingFromThreeNotesFillsNothing() {
        var p = Pos()
        p.note([40], [3, 6, 8])
        #expect(p.toggle(8, at: 40) == nil)
    }

    @Test func aLoneFirstNoteIsNotEarned() {
        var p = Pos()
        #expect(p.toggle(4, at: 40) == nil)
    }

    @Test func aLoneFirstNoteIsNotEarnedEvenInAFullyNotedHouse() {
        var p = Pos()
        p.note(Self.row0.filter { $0 != 4 }, [1, 2])
        #expect(p.toggle(5, at: 4) == nil)
    }

    @Test func aNakedSingleThatClashesWithAPlacedDigitIsNotFilled() {
        var p = Pos()
        p.values[44] = 3   // same row as r5c5
        p.note([40], [3, 8])
        #expect(p.toggle(8, at: 40) == nil)
    }

    @Test func removingTheLastNoteFillsNothing() {
        var p = Pos()
        p.note([40], [3])
        #expect(p.toggle(3, at: 40) == nil)
    }

    @Test func aFilledCellIsNeverEarned() {
        var p = Pos()
        p.values[40] = 2
        #expect(EarnedDigit.find(values: p.values, notes: p.notes, cell: 40, digit: 5, before: 0) == nil)
    }

    // MARK: Hidden singles, added note

    @Test func addingTheOnlyCopyInAFullyNotedRowFillsIt() {
        var p = Pos()
        p.note(Self.row0, [1, 2])
        #expect(p.toggle(5, at: 4) == Candidate(4, 5))
    }

    @Test func addingTheOnlyCopyInAFullyNotedColumnFillsIt() {
        var p = Pos()
        p.note(Self.col0, [1, 2])
        #expect(p.toggle(5, at: 36) == Candidate(36, 5))
    }

    @Test func addingTheOnlyCopyInAFullyNotedBoxFillsIt() {
        var p = Pos()
        p.note(Self.box0, [1, 2])
        #expect(p.toggle(5, at: 10) == Candidate(10, 5))
    }

    @Test func aHouseWithAnUnnotedEmptyCellIsNotWorkedOut() {
        var p = Pos()
        p.note(Self.row0.filter { $0 != 7 }, [1, 2])
        #expect(p.toggle(5, at: 4) == nil)
    }

    @Test func placedCellsDontNeedNotes() {
        var p = Pos()
        p.values[0] = 9; p.values[1] = 8; p.values[2] = 7
        p.note(Array(3..<9), [1, 2])
        #expect(p.toggle(5, at: 4) == Candidate(4, 5))
    }

    @Test func aHouseThatAlreadyHasTheDigitIsSkipped() {
        var p = Pos()
        p.values[0] = 5
        p.note(Array(1..<9), [1, 2])
        // The row has its 5; adding a 5 note elsewhere in it earns nothing.
        #expect(p.toggle(5, at: 4) == nil)
    }

    @Test func aSecondCopyInTheHouseMeansNoSingle() {
        var p = Pos()
        p.note(Self.row0, [1, 2])
        p.notes[6] |= Mask.bit(5)
        #expect(p.toggle(5, at: 4) == nil)
    }

    @Test func aHiddenSingleThatClashesElsewhereIsNotFilled() {
        var p = Pos()
        p.note(Self.row0, [1, 2])
        p.values[40] = 5   // column 5 already has a 5
        #expect(p.toggle(5, at: 4) == nil)
    }

    // MARK: Hidden singles, removed note

    @Test func removingTheLastRivalFillsTheOtherCell() {
        var p = Pos()
        p.note(Self.row0, [1, 2])
        p.notes[0] |= Mask.bit(5); p.notes[6] |= Mask.bit(5)
        #expect(p.toggle(5, at: 0) == Candidate(6, 5))
    }

    @Test func removingTheLastRivalInABoxFillsTheOtherCell() {
        var p = Pos()
        p.note(Self.box0, [1, 2])
        p.notes[0] |= Mask.bit(7); p.notes[20] |= Mask.bit(7)
        #expect(p.toggle(7, at: 20) == Candidate(0, 7))
    }

    @Test func removingARivalLeavingTwoFillsNothing() {
        var p = Pos()
        p.note(Self.row0, [1, 2])
        for c in [0, 3, 6] { p.notes[c] |= Mask.bit(5) }
        #expect(p.toggle(5, at: 0) == nil)
    }

    @Test func removingTheOnlyCopyFillsNothing() {
        var p = Pos()
        p.note(Self.row0, [1, 2])
        p.notes[0] |= Mask.bit(5)
        #expect(p.toggle(5, at: 0) == nil)
    }

    @Test func aNakedSingleComesBeforeAHiddenOne() {
        var p = Pos()
        p.note(Self.row0, [1, 2])
        p.notes[0] = Mask.from([4, 5]); p.notes[6] |= Mask.bit(5)
        // Removing the 5 from r1c1 leaves it a 4 (naked) and r1c7 the row's only 5 (hidden).
        #expect(p.toggle(5, at: 0) == Candidate(0, 4))
    }

    @Test func itReadsTheNotesNotTheSolution() {
        // Any position will do: there's no solution involved. A wrong conclusion from wrong notes
        // still fills, as typing it would.
        var p = Pos()
        p.note([40], [1, 9])
        #expect(p.toggle(1, at: 40) == Candidate(40, 9))
    }
}
