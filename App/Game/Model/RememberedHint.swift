import SudokuCore

/// The last hint shown and the board it was shown on (`Game.lastHint`).
struct RememberedHint {
    var session: HintSession
    var values: [UInt8]
    var notes: [DigitMask]
}

extension Hint {
    /// Whether two hints point at the same move: the same step, or the same cells to fix.
    func sameStep(as other: Hint) -> Bool {
        switch (self, other) {
        case let (.step(a, _), .step(b, _)):
            a.technique == b.technique && Set(a.placements) == Set(b.placements) && Set(a.eliminations) == Set(b.eliminations)
        case let (.move(a), .move(b)):
            b.continues(a)
        case let (.unfinishedNotes(a), .unfinishedNotes(b)):
            Set(a.additions) == Set(b.additions)
        case let (.clashingNotes(a), .clashingNotes(b)):
            a.note == b.note
        default:
            false
        }
    }
}
