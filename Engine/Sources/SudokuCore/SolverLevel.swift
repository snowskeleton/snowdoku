import Foundation

/// A player's skill on the app's own scale of levels, worked out on the device: the highest level
/// they solved cleanly at least `needed` times in their last `window` games.
///
/// Each game counts at its *effective level*: the level of the hardest technique the player found
/// themselves (no hint, no wrong digit on that move), provided they finished within `timeFactor`
/// times what the puzzle's moves should take. So a hard puzzle that goes badly costs nothing (it
/// counts at whatever the player did find), and the level only drops as clean solves at it age out
/// of the window.
public struct SolverLevel: Codable, Equatable, Sendable {
    /// Games remembered.
    public static let window = 20
    /// Clean solves at a level (or above) that earn it.
    public static let needed = 3
    /// A solve slower than this many times its reference time doesn't count.
    public static let timeFactor = 2.0

    /// Each recent game's effective level, oldest first; nil for one that didn't count (too slow,
    /// or nothing found unaided).
    public private(set) var recent: [Level?] = []

    public init() {}

    /// The player's level; nil until they have `needed` clean solves.
    public var level: Level? {
        let solved = recent.compactMap { $0 }.sorted(by: >)
        return solved.count >= Self.needed ? solved[Self.needed - 1] : nil
    }

    /// One digit placed, as the solve's move tracking saw it.
    public struct Move: Equatable, Sendable {
        public var technique: Technique
        /// Made with no hint and no wrong digit along the way.
        public var unaided: Bool

        public init(technique: Technique, unaided: Bool = true) {
            self.technique = technique
            self.unaided = unaided
        }

        /// How long it takes a player of the technique's level to find it.
        var referenceSeconds: Double {
            switch technique {
            case .fullHouse: 3
            case .hiddenSingleBox: 5
            case .nakedSingle, .hiddenSingleLine: 8
            case .pairSingleBox: 10
            case .pairSingleLine: 12
            default:
                switch technique.level.tier {
                case .beginner, .easy: 20
                case .medium: 35
                case .hard: 50
                case .expert: 70
                case .master: 90
                case .impossible: 120
                }
            }
        }
    }

    /// Time for a first look at the board, before the first move.
    public static let warmUpSeconds = 30.0

    /// How long the moves should take a player of the puzzle's level: their reference times added
    /// up, so a harder puzzle gets a little more time for its harder moves, not for its level.
    public static func referenceSeconds(_ moves: [Move]) -> Double {
        warmUpSeconds + moves.reduce(0) { $0 + $1.referenceSeconds }
    }

    /// The level a finished game counts at, or nil if it doesn't count.
    public static func effectiveLevel(seconds: Double, moves: [Move]) -> Level? {
        guard !moves.isEmpty, seconds <= timeFactor * referenceSeconds(moves) else { return nil }
        return moves.filter { $0.unaided && $0.technique != .bruteForce }.map(\.technique.level).max()
    }

    /// Counts a finished game.
    public mutating func record(seconds: Double, moves: [Move]) {
        recent.append(Self.effectiveLevel(seconds: seconds, moves: moves))
        if recent.count > Self.window { recent.removeFirst(recent.count - Self.window) }
    }
}
