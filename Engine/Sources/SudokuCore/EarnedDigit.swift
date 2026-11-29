/// The app's "Fill in earned digits": tapping a note the player's own notes have already proved
/// enters it as a digit instead of removing it. Nothing ever fills by itself; the player confirms
/// each digit by tapping its note, in that cell.
///
/// A note `d` in cell `c` is earned when either
/// - **naked single**: it's the cell's only note. Tapping it is the player's say-so, whether they
///   removed the others or only ever noted this one.
/// - **hidden single**: in one of the cell's houses (row, column or box) with no `d` placed yet,
///   every empty cell has notes and `c` is the only one noting `d`. A house with an un-noted
///   empty cell hasn't been worked out, so a missing note there doesn't mean "excluded".
///
/// Never earned: a digit that clashes with one already placed in the cell's houses. It reads only
/// the player's notes and digits, never the solution, so a wrong conclusion is entered (and
/// counted) just as if the player had typed it.
public enum EarnedDigit {
    /// - Parameters:
    ///   - values: the board's digits (0 = empty).
    ///   - notes: every cell's notes, before the tap.
    public static func isEarned(_ d: Int, at c: Int, values: [UInt8], notes: [DigitMask]) -> Bool {
        let bit = Mask.bit(d)
        guard values[c] == 0, notes[c] & bit != 0, fits(d, at: c, values) else { return false }
        if notes[c] == bit { return true }
        return Geometry.housesOfCell[c].contains { h in
            let house = Geometry.houses[h]
            guard !house.contains(where: { values[$0] == UInt8(d) }) else { return false }
            return house.allSatisfy { x in
                values[x] != 0 || (notes[x] != 0 && (x == c || notes[x] & bit == 0))
            }
        }
    }

    /// No copy of `d` is placed in any house of `c`.
    static func fits(_ d: Int, at c: Int, _ values: [UInt8]) -> Bool {
        !Geometry.peers[c].contains { values[$0] == UInt8(d) }
    }
}
