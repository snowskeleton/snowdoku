/// The app's "Smart Entry": one button for notes and digits. The pad enters notes, and a press
/// on a digit that logic proves goes in as a digit instead. It reads the player's digits and
/// eliminations, never the solution, so wrong eliminations can prove a wrong digit, entered and
/// counted as if typed.
///
/// A digit `d` is proven in empty cell `c` (no `d` among its peers) when everything else is
/// crossed out:
/// - **the cell**: every other digit is crossed out of it; or
/// - **a house** of the cell: every other empty cell there has `d` crossed out.
///
/// What counts as crossed out depends on whether the player noted `d` in `c`:
/// - **Not noted**: only the placed digits (a peer holds that digit). So a press on an empty or
///   un-noted cell enters a digit only for a naked or hidden single the board itself forces; for
///   anything else it adds the note.
/// - **Noted**: the placed digits, or the player's own eliminations (`ruledOut`): the note is the
///   player's claim, and their removals elsewhere are the reasoning behind it. A note never
///   written can't have been ruled out, so notes the player hasn't got to yet prove nothing,
///   whichever way they take notes. Nor does a note taken back right after it was added (a tap or
///   a whole drag), or one Unfill took back (`Journal.ruledOut`).
///
/// A digit the player took back out right after it went in is declined there (`declined`): it
/// isn't proven in that cell again until the player notes it there again (so the next press adds
/// the note, and the one after enters it, if it's still proven).
public enum SmartEntry {
    /// - Parameters:
    ///   - values: the board's digits (0 = empty).
    ///   - notes: the board's notes. Whether `d` is noted in `c` decides whether `ruledOut` counts.
    ///   - ruledOut: the notes each cell lost to the player's (or a placed digit's) eliminations.
    ///   - declined: the digits each cell had taken back out right after they went in.
    public static func isProven(_ d: Int, at c: Int, values: [UInt8], notes: [DigitMask], ruledOut: [DigitMask], declined: [DigitMask]) -> Bool {
        let bit = Mask.bit(d)
        guard values[c] == 0, declined[c] & bit == 0, !sees(d, from: c, values) else { return false }
        let noted = notes[c] & bit != 0
        func crossedOut(_ e: Int, at x: Int) -> Bool {
            (noted && ruledOut[x] & Mask.bit(e) != 0) || sees(e, from: x, values)
        }
        if (1...9).allSatisfy({ $0 == d || crossedOut($0, at: c) }) { return true }
        return Geometry.housesOfCell[c].contains { h in
            Geometry.houses[h].allSatisfy { x in x == c || values[x] != 0 || crossedOut(d, at: x) }
        }
    }

    /// A copy of `d` is placed in one of `c`'s houses.
    static func sees(_ d: Int, from c: Int, _ values: [UInt8]) -> Bool {
        Geometry.peers[c].contains { values[$0] == UInt8(d) }
    }
}
