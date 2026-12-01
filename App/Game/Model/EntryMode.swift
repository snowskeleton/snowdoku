import SudokuCore

/// What a digit enters: the digit itself, or a note drawn in a given style.
enum EntryMode: Equatable, Hashable {
    case value
    case note(NoteKind)

    var isNote: Bool { self != .value }
    /// The note style, for a note mode.
    var noteKind: NoteKind? {
        if case .note(let k) = self { return k }
        return nil
    }
}
