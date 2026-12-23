import SudokuCore

/// Settings → Entry → Solving method: whether hints work with few notes, or read the player's as complete.
extension SolvingMethod: @retroactive Identifiable {
    public var id: String { rawValue }

    /// The method for players who never picked one.
    static let standard: SolvingMethod = .snyder

    var label: String {
        switch self {
        case .snyder: "Snyder"
        case .fullNotes: "Full notes"
        }
    }

    var footer: String {
        switch self {
        case .snyder:
            "Note a digit in a box only when it has two spots there. Hints work the same way, and ask for more notes only when you need them."
        case .fullNotes:
            "Note every digit that fits in every cell. Hints read your notes as complete."
        }
    }
}
