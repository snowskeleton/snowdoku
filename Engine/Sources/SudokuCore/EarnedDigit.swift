/// The app's "Fill in earned digits": tapping a note the player's own notes have already proved
/// enters it as a digit instead of removing it. Nothing ever fills by itself; the player confirms
/// each digit by tapping its note, in that cell.
///
/// Players note in different ways (every candidate cell by cell, or one digit at a time across the
/// board, so most cells hold a single note for a while), so a note counts as proved only when the
/// player has visibly ruled out the alternatives. A note `d` in cell `c` is earned when either
/// - **naked single**: it's the cell's only note, and the cell has had other notes since it was
///   last empty (`everNoted`) that are now gone. A cell that has only ever held this one note
///   proves nothing: in one-digit-at-a-time noting, every cell looks like that.
/// - **last in a house**: in one of the cell's houses (row, column or box) with no `d` placed,
///   `c` is the only cell noting `d`, and the house shows it was worked out: another of its empty
///   cells used to note `d` (the player or a placed digit removed it), or every empty cell in it
///   has notes. A lone note in an un-noted house is just a first note, not the last one left.
///
/// Never earned: a digit that clashes with one already placed in the cell's houses. It reads only
/// the player's notes and digits, never the solution, so a wrong conclusion is entered (and
/// counted) just as if the player had typed it.
public enum EarnedDigit {
    /// - Parameters:
    ///   - values: the board's digits (0 = empty).
    ///   - notes: every cell's notes, before the tap.
    ///   - everNoted: every note each cell has had since it last held a digit.
    public static func isEarned(_ d: Int, at c: Int, values: [UInt8], notes: [DigitMask], everNoted: [DigitMask]) -> Bool {
        let bit = Mask.bit(d)
        guard values[c] == 0, notes[c] & bit != 0, fits(d, at: c, values) else { return false }
        if notes[c] == bit && (everNoted[c] | bit) != bit { return true }
        return Geometry.housesOfCell[c].contains { h in
            let house = Geometry.houses[h]
            guard !house.contains(where: { values[$0] == UInt8(d) }) else { return false }
            let others = house.filter { $0 != c && values[$0] == 0 }
            guard !others.contains(where: { notes[$0] & bit != 0 }) else { return false }
            return others.contains { everNoted[$0] & bit != 0 } || others.allSatisfy { notes[$0] != 0 }
        }
    }

    /// No copy of `d` is placed in any house of `c`.
    static func fits(_ d: Int, at c: Int, _ values: [UInt8]) -> Bool {
        !Geometry.peers[c].contains { values[$0] == UInt8(d) }
    }
}
