import Foundation
import SudokuCore

/// A digit chosen on a pad with no cell selected; tapping cells then applies it.
struct ArmedDigit: Equatable {
    var digit: Int
    var mode: EntryMode

    init(digit: Int, mode: EntryMode) { self.digit = digit; self.mode = mode }

    /// The older two-field form (logs and tests): a small digit enters notes of `kind`.
    init(digit: Int, small: Bool, kind: NoteKind = .grid) {
        self.init(digit: digit, mode: small ? .note(kind) : .value)
    }

    /// Armed from a notes key.
    var small: Bool { mode.isNote }
    /// How the notes it adds are drawn (grid for a big digit).
    var kind: NoteKind { mode.noteKind ?? .grid }
}
