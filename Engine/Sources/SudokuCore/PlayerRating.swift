import Foundation

/// A player's skill as an Elo number, worked out on the device from the puzzles they solve. Each
/// solve is a match against the puzzle, whose strength is its level (`Rating.level`): 600 at
/// Beginner 1, 100 more per level, 2600 at Impossible. A new player starts at 1000 (Easy 3).
///
/// The match's result comes from the solve's moves (one per digit placed, each with the technique
/// it needed): how much of the puzzle's hard part the player found without hints, and how fast
/// they went against what the puzzle's moves should take a player of its level. A player of a
/// puzzle's level who solves it cleanly at its pace draws, and so stays where they are.
public struct PlayerRating: Codable, Equatable, Sendable {
    /// The Elo number.
    public private(set) var elo: Double
    /// Solves counted so far, which settle the K factor.
    public private(set) var games: Int

    public static let pointsPerLevel = 100.0
    public static let start = PlayerRating(elo: strength(of: .easy3), games: 0)

    public init(elo: Double, games: Int) {
        self.elo = elo
        self.games = games
    }

    /// The rating as shown and reported.
    public var value: Int { Int(elo.rounded()) }

    /// A puzzle's strength: its level on the Elo scale.
    public static func strength(of level: Level) -> Double { 600 + Double(level.index) * pointsPerLevel }

    /// One digit placed, as the solve's move tracking saw it.
    public struct Move: Equatable, Sendable {
        public var technique: Technique
        /// The furthest hint shown for it (`HintLevel` raw value), nil for none.
        public var hintLevel: Int?
        /// The hint's Apply button made it.
        public var applied: Bool

        public init(technique: Technique, hintLevel: Int? = nil, applied: Bool = false) {
            self.technique = technique
            self.hintLevel = hintLevel
            self.applied = applied
        }

        /// How much of the move a hint gave away: a nudge 40%, each further level 15% more, the
        /// answer or Apply all of it.
        var givenAway: Double {
            if applied { return 1 }
            guard let h = hintLevel else { return 0 }
            return min(1, 0.4 + 0.15 * Double(h))
        }

        /// The move's share of the puzzle's challenge: doubles with each level of its technique,
        /// so a Hard 1 move weighs as much as 512 Beginner 1 moves and one hard move is most of a puzzle.
        var weight: Double { pow(2, Double(technique.level.index)) }

        /// How long it takes a player of the technique's level to find it.
        var referenceSeconds: Double {
            switch technique {
            case .fullHouse: 3
            case .hiddenSingleBox: 5
            case .nakedSingle, .hiddenSingleLine: 8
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

    /// How long the moves should take a player of the puzzle's level: their reference times
    /// added up, so a puzzle with more hard moves gets more time, while a puzzle's level alone
    /// adds none (a Master player is as quick on Master puzzles as a Beginner on Beginner ones).
    public static func referenceSeconds(_ moves: [Move]) -> Double {
        warmUpSeconds + moves.reduce(0) { $0 + $1.referenceSeconds }
    }

    /// The share of the puzzle's challenge (move weights) the player found themselves, 0...1.
    public static func credit(_ moves: [Move]) -> Double {
        let total = moves.reduce(0) { $0 + $1.weight }
        guard total > 0 else { return 1 }
        return moves.reduce(0) { $0 + $1.weight * (1 - $1.givenAway) } / total
    }

    /// The match's result, 0 (a loss) to 0.95 (a win), as the product of:
    /// - speed: 0.5 at the reference time, and each doubling of speed triples the odds (0.75 at
    ///   half the time, 0.25 at twice it), so twice as fast is worth about two levels;
    /// - credit: the share of the challenge found without hints, so a hint on the one hard move
    ///   of a puzzle loses the match;
    /// - 0.9 per hint asked (any hint, the wrong-digits check too) and 0.95 per mistake.
    /// Held to 0.95, so playing only far easier puzzles stops paying about five levels above them.
    public static func score(seconds: Double, moves: [Move], mistakes: Int, hints: Int) -> Double {
        let ratio = max(seconds, 1) / referenceSeconds(moves)
        let speed = 1 / (1 + pow(ratio, log2(3)))
        let s = speed * credit(moves) * pow(0.9, Double(max(hints, 0))) * pow(0.95, Double(max(mistakes, 0)))
        return min(0.95, s)
    }

    /// The expected result against a puzzle of this level (the Elo formula, 400-point scale).
    public func expected(against level: Level) -> Double {
        1 / (1 + pow(10, (Self.strength(of: level) - elo) / 400))
    }

    /// How far a result moves the rating: 160 on the first solve, about 57 after 20, settling to 32.
    public var k: Double { 32 + 128 / (1 + Double(games) / 5) }

    /// Counts a finished puzzle.
    public mutating func record(level: Level, seconds: Double, moves: [Move], mistakes: Int, hints: Int) {
        let s = Self.score(seconds: seconds, moves: moves, mistakes: mistakes, hints: hints)
        elo += k * (s - expected(against: level))
        games += 1
    }
}
