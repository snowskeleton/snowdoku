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
        case .step, .unfinishedNotes, .clashingNotes: true
        default: false
        }
    }
}
