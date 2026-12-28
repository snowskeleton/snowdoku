/// How the player solves, which sets the order hints look for moves in. Ratings always use the
/// Snyder order (`HumanSolver.allStrategies`).
public enum SolvingMethod: String, CaseIterable, Codable, Sendable {
    /// The Snyder method: note a digit in a box only when it has two spots there (or three,
    /// on one line or with two of them on another digit's pair), place what those marks allow, and note every candidate only once they stop helping.
    /// Hints read a note the player never wrote as not looked at yet, never as ruled out.
    case snyder
    /// Every candidate noted from the start. Hints read the player's notes as complete.
    case fullNotes
}
