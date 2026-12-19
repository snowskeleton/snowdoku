import Foundation
import Observation
import SudokuCore

/// How (and whether) the player is told about mistakes.
enum MistakeMode: String, CaseIterable, Identifiable {
    case off, conflicts, solution
    var id: String { rawValue }
    var label: String {
        switch self {
        case .off: "Off"
        case .conflicts: "Rule conflicts"
        case .solution: "Wrong digits"
        }
    }
    /// What the choice does, under the picker on Settings → Mistakes.
    var detail: String? {
        switch self {
        case .off: nil
        case .conflicts: "Red when a digit repeats in a row, column or box."
        case .solution: "Red when a digit is wrong, with a count at the top."
        }
    }
}
