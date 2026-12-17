import SudokuCore

/// Settings → Entry → Solving method: the order hints look for moves in, and how they read notes.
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
            "Note a digit in a box only when it has two spots there. Hints place what those pairs allow, and ask for full notes when pairs stop helping."
        case .fullNotes:
            "Note every digit that fits in every cell. Hints read your notes as complete."
        }
    }
}
