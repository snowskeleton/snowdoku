import Foundation
import Observation
import SudokuCore

struct HintSession {
    var hint: Hint
    var level: HintLevel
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
