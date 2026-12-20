import Foundation
import SudokuCore

/// The notation for notes that don't come from the one-pad Notes / Center keys: the two-pad notes
/// pad, Shift (keyboard and click) and Fill.
enum NoteNotation: String, CaseIterable, Identifiable {
    /// Always the 3x3 grid; centered notes only from the Center key.
    case manual
    /// Centered for a naked single, pair, triple or quad (`Game.isLocked`), the grid otherwise,
    /// changing as notes come and go.
    case auto
    /// The style for players who never picked one (see `PadLayout.standard`).
    static let standard: NoteNotation = .auto

    var id: String { rawValue }
    var label: String {
        switch self {
        case .manual: "Manual"
        case .auto: "Auto"
        }
    }
    var kind: NoteKind { self == .auto ? .auto : .grid }
}
