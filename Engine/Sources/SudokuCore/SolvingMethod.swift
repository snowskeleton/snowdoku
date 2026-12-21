/// How the player solves, which sets the order hints look for moves in. Ratings always use the
/// Snyder order (`HumanSolver.allStrategies`).
public enum SolvingMethod: String, CaseIterable, Codable, Sendable {
    /// The Snyder method: note a digit in a box only when it has two spots there (or three on one
    /// line), place what those marks allow, and note every candidate only once they stop helping.
    /// Hints read a note the player never wrote as not looked at yet, never as ruled out.
    case snyder
    /// Every candidate noted from the start. Hints read the player's notes as complete.
    case fullNotes

    /// The techniques a Snyder player finds without full notes: the singles, the Pair Singles, and
    /// the moves box marks show (Pointing, Claiming, and the hidden subsets: two or three digits
    /// that, from the placed digits and the marks, can only share the same cells of a house).
    /// Anything else needs the cells it works on noted in full.
    public static let snyderToolkit: Set<Technique> = [
        .fullHouse, .hiddenSingleBox, .hiddenSingleLine, .nakedSingle, .pairSingleBox, .pairSingleLine,
        .pointing, .claiming, .hiddenPair, .hiddenTriple,
    ]
}
