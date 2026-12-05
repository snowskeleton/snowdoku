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
/// - **Not noted**: nothing, unless the player lets Smart Entry enter singles they haven't noted
///   (`Logic.unnotedSingles`, off by default in the app): the press only adds the note, and the
///   next press can enter it. With it, only the board counts: the placed digits, and the moves on
///   top of them the player lets Smart Entry use (`Logic`: pointing and claiming, naked and hidden
///   pairs; `boardCandidates`), so a press on an un-noted cell enters a digit only for a naked or
///   hidden single the board forces. Pointing, claiming and pairs count only once the player has
///   noted them (see `boardCandidates`): Smart Entry never uses a pattern the player hasn't found.
/// - **Noted**: the board, or (with `Logic.eliminations`) the player's own eliminations (`ruledOut`): the note is the
///   player's claim, and their removals elsewhere are the reasoning behind it. A note never
///   written can't have been ruled out, so notes the player hasn't got to yet prove nothing,
///   whichever way they take notes. Nor does a note taken back right after it was added (a tap or
///   a whole drag), or one Unfill took back (`Journal.ruledOut`).
///
/// A digit the player took back out right after it went in is declined there (`declined`): it
/// isn't proven in that cell again until the player notes it there again (so the next press adds
/// the note, and the one after enters it, if it's still proven).
public enum SmartEntry {
    /// What Smart Entry may use to prove a digit, beyond the placed digits (always). A setting.
    public struct Logic: OptionSet, Hashable, Sendable {
        public let rawValue: Int
        public init(rawValue: Int) { self.rawValue = rawValue }
        /// The notes the player took out (`ruledOut`), for a digit noted in the pressed cell.
        public static let eliminations = Logic(rawValue: 1 << 0)
        /// Pointing and claiming (locked candidates) on the board.
        public static let pointingAndClaiming = Logic(rawValue: 1 << 1)
        /// Naked pairs the player has noted: two cells of a house that can only hold the same two
        /// digits, by the board, and whose notes are exactly those two digits.
        public static let nakedPairs = Logic(rawValue: 1 << 2)
        /// Hidden pairs the player has noted: two digits that can only go in the same two cells of
        /// a house, by the board, noted in both cells and in no other cell of the house.
        public static let hiddenPairs = Logic(rawValue: 1 << 3)
        /// A digit not noted in the pressed cell may go in when the board alone forces it. Without
        /// it a press on an un-noted digit only notes it: Smart Entry acts only on what the player
        /// has marked.
        public static let unnotedSingles = Logic(rawValue: 1 << 4)
        public static let all: Logic = [.eliminations, .pointingAndClaiming, .nakedPairs, .hiddenPairs, .unnotedSingles]
    }

    /// - Parameters:
    ///   - values: the board's digits (0 = empty).
    ///   - notes: the board's notes. Whether `d` is noted in `c` decides whether `ruledOut` counts.
    ///   - ruledOut: the notes each cell lost to the player's (or a placed digit's) eliminations.
    ///   - declined: the digits each cell had taken back out right after they went in.
    public static func isProven(_ d: Int, at c: Int, values: [UInt8], notes: [DigitMask], ruledOut: [DigitMask], declined: [DigitMask], logic: Logic = .all) -> Bool {
        let bit = Mask.bit(d)
        let board = boardCandidates(values, notes: notes, logic: logic)
        guard values[c] == 0, declined[c] & bit == 0, board[c] & bit != 0 else { return false }
        guard notes[c] & bit != 0 || logic.contains(.unnotedSingles) else { return false }
        let noted = logic.contains(.eliminations) && notes[c] & bit != 0
        func crossedOut(_ e: Int, at x: Int) -> Bool {
            board[x] & Mask.bit(e) == 0 || (noted && ruledOut[x] & Mask.bit(e) != 0)
        }
        if (1...9).allSatisfy({ $0 == d || crossedOut($0, at: c) }) { return true }
        return Geometry.housesOfCell[c].contains { h in
            Geometry.houses[h].allSatisfy { x in x == c || values[x] != 0 || crossedOut(d, at: x) }
        }
    }

    /// What each empty cell can hold by the board alone (0 for a filled cell): the digits no placed
    /// peer rules out, less what pointing and claiming (locked candidates) and naked and hidden pairs remove
    /// from them (as far as `logic` allows), over and over until nothing changes. Only
    /// eliminations: no single is placed along the way, so a digit this proves needs one move, a
    /// single, after those.
    ///
    /// A pattern counts only when the board has it **and** the player's `notes` show it, so Smart
    /// Entry never builds on one the player hasn't found (a player once got a 3 entered by a
    /// naked pair in two cells they had no notes in). A naked pair: both cells' notes are exactly
    /// the pair. A hidden pair: both digits noted in both cells, and in no other cell of the house.
    /// Pointing and claiming: the digit noted in every cell of the box (or line) that can still
    /// hold it, and in no other cell there. With `notes` nil, every pattern on the board counts
    /// (for checking the board's logic alone).
    public static func boardCandidates(_ values: [UInt8], notes: [DigitMask]? = nil, logic: Logic = .all) -> [DigitMask] {
        var cand = (0..<81).map { values[$0] != 0 ? 0 : BoardRules.candidates(at: $0, values) }
        func eliminate(_ bit: DigitMask, from cells: [Int]) -> Bool {
            var changed = false
            for x in cells where cand[x] & bit != 0 { cand[x] &= ~bit; changed = true }
            return changed
        }
        var changed = true
        while changed {
            changed = false
            if logic.contains(.nakedPairs) {
                for h in 0..<27 {
                    // Two cells that can only hold the same two digits take those digits from the house.
                    let pairs = Geometry.houses[h].filter { values[$0] == 0 && cand[$0].nonzeroBitCount == 2 }
                    for (i, a) in pairs.enumerated() {
                        for b in pairs[(i + 1)...] where cand[a] == cand[b] && notes.map({ $0[a] == cand[a] && $0[b] == cand[a] }) ?? true {
                            changed = eliminate(cand[a], from: Geometry.houses[h].filter { $0 != a && $0 != b }) || changed
                        }
                    }
                }
            }
            if logic.contains(.hiddenPairs) {
                for h in 0..<27 {
                    // Two digits with the same two cells left in a house take every other digit from those cells.
                    let spots = (1...9).map { d in Geometry.houses[h].filter { cand[$0] & Mask.bit(d) != 0 } }
                    for a in 0..<8 where spots[a].count == 2 {
                        for b in (a + 1)..<9 where spots[b] == spots[a] {
                            let keep = Mask.bit(a + 1) | Mask.bit(b + 1)
                            if let notes, !Geometry.houses[h].allSatisfy({ x in
                                spots[a].contains(x) ? notes[x] & keep == keep : notes[x] & keep == 0
                            }) { continue }
                            for x in spots[a] where cand[x] & ~keep != 0 { cand[x] &= keep; changed = true }
                        }
                    }
                }
            }
            guard logic.contains(.pointingAndClaiming) else { continue }
            for d in 1...9 {
                let bit = Mask.bit(d)
                for h in 0..<27 {
                    // A lone cell would be a hidden single: eliminating around it would be placing it.
                    let cells = Geometry.houses[h].filter { cand[$0] & bit != 0 }
                    guard cells.count >= 2 else { continue }
                    // The player's notes of d in the house have to show the same cells.
                    if let notes, Geometry.houses[h].filter({ notes[$0] & bit != 0 }) != cells { continue }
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
