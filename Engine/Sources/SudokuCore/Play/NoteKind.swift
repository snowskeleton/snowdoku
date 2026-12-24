/// How a cell draws its notes. Set by the note last added to the cell.
public enum NoteKind: String, Codable, Sendable, Equatable {
    /// Each digit in its spot of the cell's 3x3 grid.
    case grid
    /// The digits side by side in the middle.
    case center
    /// As Settings → Note style says when they're drawn: with Auto, centered for a naked single, pair
    /// or triple and in the grid otherwise; with Manual, in the grid.
    case auto
}
