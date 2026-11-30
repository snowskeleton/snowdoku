/// The app's "Fill in earned digits", which lets a player stay in Notes the whole game: tapping
/// the last note left (in its cell, or of its digit in a row, column or box) enters it as a digit
/// instead of removing it. Nothing ever fills by itself; the player confirms each digit by
/// tapping its note, in that cell.
///
/// "Last" has to mean the player ruled the alternatives out, not that they haven't noted them yet:
/// players who note one digit at a time across the board have a single note in most cells for a
/// while, and a first note isn't a last one. So a note `d` in cell `c` is earned when it's the
/// last one left in one of these places, and something shows the rest were ruled out:
/// - **its cell**: `d` is the cell's only note, and either the player removed another note from
///   it (`everNoted`), or every other digit is already placed among its peers.
/// - **a house** (row, column or box) with no `d` placed: no other cell there notes `d`, and
///   either another empty cell there used to note it (removed by the player or by a placed
///   digit), or every other empty cell is accounted for: it has notes, or it sees a placed `d`.
///
/// A note the placed digits alone force (`isForced`: every other digit is placed among the cell's
/// peers, or every other empty cell of a house sees a placed `d`) is always earned.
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
        guard values[c] == 0, notes[c] & bit != 0, !sees(d, from: c, values) else { return false }
        if isForced(d, at: c, values: values) { return true }
        if notes[c] == bit && (everNoted[c] & ~bit != 0 || placedAround(c, values) | bit == Mask.all) { return true }
        return Geometry.housesOfCell[c].contains { h in
            let others = Geometry.houses[h].filter { $0 != c }
            guard !others.contains(where: { values[$0] == UInt8(d) || notes[$0] & bit != 0 }) else { return false }
            let empty = others.filter { values[$0] == 0 }
            return empty.contains { everNoted[$0] & bit != 0 }
                || empty.allSatisfy { notes[$0] != 0 || sees(d, from: $0, values) }
        }
    }

    /// The placed digits alone force `d` into `c`, whatever the notes say: a naked single (every
    /// other digit is placed among its peers) or a hidden single by cross-hatching (every other
    /// empty cell of one of its houses sees a placed `d`). The app lets a second tap on a note
    /// just added fill these, since the board, not a possibly stray note, proves them.
    public static func isForced(_ d: Int, at c: Int, values: [UInt8]) -> Bool {
        guard values[c] == 0, !sees(d, from: c, values) else { return false }
        if placedAround(c, values) | Mask.bit(d) == Mask.all { return true }
        return Geometry.housesOfCell[c].contains { h in
            Geometry.houses[h].allSatisfy { x in x == c || (values[x] != 0 && values[x] != UInt8(d)) || (values[x] == 0 && sees(d, from: x, values)) }
        }
    }

    /// A copy of `d` is placed in one of `c`'s houses.
    static func sees(_ d: Int, from c: Int, _ values: [UInt8]) -> Bool {
        Geometry.peers[c].contains { values[$0] == UInt8(d) }
    }

    /// The digits placed among `c`'s peers.
    static func placedAround(_ c: Int, _ values: [UInt8]) -> DigitMask {
        Geometry.peers[c].reduce(0) { m, p in values[p] == 0 ? m : m | Mask.bit(Int(values[p])) }
    }
}
