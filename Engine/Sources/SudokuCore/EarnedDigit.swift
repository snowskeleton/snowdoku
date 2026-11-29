/// The app's "Fill in earned digits": after the player toggles one note, the digit their notes
/// now force, if any. It reads only the player's own notes and digits, never the solution, so it
/// fills what the notes imply, right or wrong, just as if the player had typed it.
///
/// A digit is earned when the toggle leaves either
/// - a **naked single**: the toggled cell's notes went from two or more down to one (a removal), or
/// - a **hidden single**: in a row, column or box of the toggled cell that has no copy of the digit
///   placed, exactly one empty cell has the digit as a note, and *every* empty cell of that house has
///   notes. A house with an un-noted empty cell hasn't been worked out yet, so a missing note there
///   doesn't mean "excluded". The single may be the toggled cell (the player added the note) or
///   another cell of the house (the player removed the digit from its last rival).
///
/// Never earned: a lone first note (adding a note to a cell that had none), and a digit that clashes
/// with a digit already placed in one of the cell's houses.
public enum EarnedDigit {
    /// - Parameters:
    ///   - values: the board's digits after the toggle (0 = empty).
    ///   - notes: every cell's notes after the toggle.
    ///   - cell: the cell whose note was toggled.
    ///   - digit: the note that was toggled.
    ///   - before: that cell's notes before the toggle.
    public static func find(values: [UInt8], notes: [DigitMask], cell: Int, digit: Int, before: DigitMask) -> Candidate? {
        guard values[cell] == 0, notes[cell] != before else { return nil }
        let added = notes[cell] & Mask.bit(digit) != 0
        // A lone first note is a guess being written down, not a conclusion.
        if added && before == 0 { return nil }

        if !added, before.nonzeroBitCount >= 2, notes[cell].nonzeroBitCount == 1 {
            let x = Mask.first(notes[cell])
            if fits(x, at: cell, values) { return Candidate(cell, x) }
        }

        let bit = Mask.bit(digit)
        // Box first, then row and column: the order a player usually scans.
        let houses = Geometry.housesOfCell[cell]
        for h in [houses[2], houses[0], houses[1]] {
            let house = Geometry.houses[h]
            guard !house.contains(where: { values[$0] == UInt8(digit) }) else { continue }
            let empty = house.filter { values[$0] == 0 }
            guard empty.allSatisfy({ notes[$0] != 0 }) else { continue }
            let holders = empty.filter { notes[$0] & bit != 0 }
            guard holders.count == 1, let t = holders.first else { continue }
            if fits(digit, at: t, values) { return Candidate(t, digit) }
        }
        return nil
    }

    /// No copy of `d` is placed in any house of `c`.
    static func fits(_ d: Int, at c: Int, _ values: [UInt8]) -> Bool {
        !Geometry.peers[c].contains { values[$0] == UInt8(d) }
    }
}
