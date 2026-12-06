import Foundation

/// A player's skill, worked out on the device from the puzzles they solve, Elo style: each solve is
/// a match against the puzzle, whose strength is its level (`Rating.level`). A clean, quick solve
/// is a win, a slow one with hints and mistakes a draw or a loss, and the rating moves by how much
/// better or worse that went than the two strengths predicted.
///
/// Internally it's an Elo number on a scale of 150 points per level (Beginner 1 at 0, Impossible
/// at 3150); `value` maps it to a whole number from 1 to 100, about 4 points per level.
public struct PlayerRating: Codable, Equatable, Sendable {
    /// The Elo number.
    public private(set) var elo: Double
    /// Solves counted so far, which settle the K factor.
    public private(set) var games: Int

    /// Elo points between one level and the next.
    public static let pointsPerLevel = 150.0
    /// A new player starts as a player of Easy 3, and the first games move them fast.
    public static let start = PlayerRating(elo: strength(of: .easy3), games: 0)

    public init(elo: Double, games: Int) {
        self.elo = elo
        self.games = games
    }

    /// The rating shown and reported: 1 to 100, 1 two levels below Beginner 1 and 100 two levels
    /// above Impossible.
    public var value: Int {
        let low = -2 * Self.pointsPerLevel, high = Self.strength(of: .impossible) + 2 * Self.pointsPerLevel
        return min(100, max(1, Int((1 + 99 * (elo - low) / (high - low)).rounded())))
    }

    /// A puzzle's strength: its level on the Elo scale.
    public static func strength(of level: Level) -> Double { Double(level.index) * pointsPerLevel }

    /// How long a player of the puzzle's level takes to solve it: 4 minutes at Beginner 1, ten
    /// times that at Impossible, growing evenly (by a factor) level to level.
    public static func referenceSeconds(for level: Level) -> Double {
        240 * pow(10, Double(level.index) / Double(Level.impossible.index))
    }

    /// The match's result, 0 (a loss) to 1 (a win). A clean solve scores 0.5 to 1 by speed: 1 at
    /// half the reference time or less, 0.875 at the reference time, an eighth less for each
    /// doubling, and 0.5 (a draw) at 8× or slower. Each hint then takes a fifth off (five hints are a loss), and each
    /// mistake 0.05 (at most 0.25). A perfect result is held to 0.95 so a player who only plays
    /// puzzles far below them stops climbing about three levels above those puzzles.
    public static func score(level: Level, seconds: Double, mistakes: Int, hints: Int) -> Double {
        let ratio = max(seconds, 1) / referenceSeconds(for: level)
        let speed = min(1, max(0, 0.75 - 0.25 * log2(ratio)))
        var s = 0.5 + 0.5 * speed
        s *= max(0, 1 - 0.2 * Double(hints))
        s -= 0.05 * Double(min(max(mistakes, 0), 5))
        return min(0.95, max(0, s))
    }

    /// The expected result against a puzzle of this level (the Elo formula, 400-point scale).
    public func expected(against level: Level) -> Double {
        1 / (1 + pow(10, (Self.strength(of: level) - elo) / 400))
    }

    /// How far a result moves the rating: 160 on the first solve, settling to 32 (a fifth of a level
    /// at most) as solves add up; about 57 after 20 solves.
    public var k: Double { 32 + 128 / (1 + Double(games) / 5) }

    /// Counts a finished puzzle.
    public mutating func record(level: Level, seconds: Double, mistakes: Int, hints: Int) {
        let s = Self.score(level: level, seconds: seconds, mistakes: mistakes, hints: hints)
        elo += k * (s - expected(against: level))
        games += 1
    }
}
