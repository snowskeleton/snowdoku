/// The app's "Smart Entry": one button for notes and digits. The pad enters notes, and a press
/// on a digit the board and the player's own eliminations prove goes in as a digit instead,
/// noted or not. It reads the player's digits and eliminations, never the solution, so wrong
/// eliminations can prove a wrong digit, entered and counted as if typed.
///
/// A digit `d` is proven in empty cell `c` (no `d` among its peers) when everything else is
/// crossed out, by the board (a placed digit) or by the player (`ruledOut`):
/// - **the cell**: every other digit is placed among its peers or was ruled out of the cell; or
/// - **a house** of the cell: every other empty cell there sees a placed `d` or had `d` ruled out.
///
/// A note that was never written can't have been ruled out, so notes the player hasn't got to yet
/// prove nothing, whichever way they take notes (a cell at a time or a digit at a time). Nor does
/// a note taken back right after it was added, or one Unfill took back (`Journal.ruledOut`).
///
/// A digit the player took back out right after it went in is declined there (`declined`): it
/// isn't proven in that cell again until the player notes it there again (so the next press adds
/// the note, and the one after enters it, if it's still proven).
public enum SmartEntry {
    /// - Parameters:
    ///   - values: the board's digits (0 = empty).
    ///   - ruledOut: the notes each cell lost to the player's (or a placed digit's) eliminations.
    ///   - declined: the digits each cell had taken back out right after they went in.
    public static func isProven(_ d: Int, at c: Int, values: [UInt8], ruledOut: [DigitMask], declined: [DigitMask]) -> Bool {
        let bit = Mask.bit(d)
        guard values[c] == 0, declined[c] & bit == 0, !sees(d, from: c, values) else { return false }
        func crossedOut(_ e: Int, at x: Int) -> Bool {
            ruledOut[x] & Mask.bit(e) != 0 || sees(e, from: x, values)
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
