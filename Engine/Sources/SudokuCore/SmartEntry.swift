/// The app's "Smart Entry": one button for notes and digits. The pad enters notes, and a press
/// on a digit that logic proves goes in as a digit instead. It reads the player's digits and
/// eliminations, never the solution, so wrong eliminations can prove a wrong digit, entered and
/// counted as if typed.
///
/// A digit `d` is proven in empty cell `c` (the board leaves it possible there) when everything
/// else is crossed out:
/// - **the cell**: every other digit is crossed out of it; or
/// - **a house** of the cell: every other empty cell there has `d` crossed out.
///
/// What counts as crossed out depends on whether the player noted `d` in `c`:
/// - **Not noted**: only the board: the placed digits, and the obvious moves on top of them,
///   pointing and claiming (`boardCandidates`). So a press on an empty or un-noted cell enters a
///   digit only for a naked or hidden single the board forces; for anything else it adds the note.
/// - **Noted**: the board, or the player's own eliminations (`ruledOut`): the note is the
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
        let board = boardCandidates(values)
        guard values[c] == 0, declined[c] & bit == 0, board[c] & bit != 0 else { return false }
        let noted = notes[c] & bit != 0
        func crossedOut(_ e: Int, at x: Int) -> Bool {
            board[x] & Mask.bit(e) == 0 || (noted && ruledOut[x] & Mask.bit(e) != 0)
        }
        if (1...9).allSatisfy({ $0 == d || crossedOut($0, at: c) }) { return true }
        return Geometry.housesOfCell[c].contains { h in
            Geometry.houses[h].allSatisfy { x in x == c || values[x] != 0 || crossedOut(d, at: x) }
        }
    }

    /// What each empty cell can hold by the board alone (0 for a filled cell): the digits no placed
    /// peer rules out, less what pointing and claiming (locked candidates) remove from them, over
    /// and over until nothing changes. Only eliminations: no single is placed along the way, so a
    /// digit this proves needs one move, a single, after the obvious ones.
    public static func boardCandidates(_ values: [UInt8]) -> [DigitMask] {
        var cand = (0..<81).map { values[$0] != 0 ? 0 : BoardRules.candidates(at: $0, values) }
        func eliminate(_ bit: DigitMask, from cells: [Int]) -> Bool {
            var changed = false
            for x in cells where cand[x] & bit != 0 { cand[x] &= ~bit; changed = true }
            return changed
        }
        var changed = true
        while changed {
            changed = false
            for d in 1...9 {
                let bit = Mask.bit(d)
                for h in 0..<27 {
                    // A lone cell would be a hidden single: eliminating around it would be placing it.
                    let cells = Geometry.houses[h].filter { cand[$0] & bit != 0 }
                    guard cells.count >= 2 else { continue }
                    if h >= 18 {
                        // Pointing: a box's d all in one row or column clears it from the rest of that line.
                        let row = Geometry.rowOf[cells[0]], col = Geometry.colOf[cells[0]]
                        for line in [cells.allSatisfy { Geometry.rowOf[$0] == row } ? row : nil,
                                     cells.allSatisfy { Geometry.colOf[$0] == col } ? 9 + col : nil].compactMap({ $0 }) {
                            changed = eliminate(bit, from: Geometry.houses[line].filter { Geometry.boxOf[$0] != h - 18 }) || changed
                        }
                    } else {
                        // Claiming: a line's d all in one box clears it from the rest of that box.
                        let box = Geometry.boxOf[cells[0]]
                        guard cells.allSatisfy({ Geometry.boxOf[$0] == box }) else { continue }
                        changed = eliminate(bit, from: Geometry.houses[18 + box].filter { !Geometry.houses[h].contains($0) }) || changed
                    }
                }
            }
        }
        return cand
    }
}
