import Foundation
import Observation
import SudokuCore

struct HintSession {
    var hint: Hint
    var level: HintLevel
    /// The rest of the last hint, which the player carried out only in part (`Step.unfinished`).
    var unfinished = false
}

extension HintSession {
    /// Whether the hint reveals itself in steps (Show more), rather than all at once.
    var steps: Bool {
        switch hint {
        case .step, .move, .unfinishedNotes, .clashingNotes: true
        default: false
        }
    }

    /// The technique it's about, if it has one: its lesson is a tap away.
    var technique: Technique? {
        switch hint {
        case .step(let s, _): s.technique
        case .move(let m): m.technique
        default: nil
        }
    }
}
