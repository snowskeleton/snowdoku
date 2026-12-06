import Foundation
import SudokuCore

/// One finished game, kept so the statistics can chart progress over time.
struct SolveRecord: Codable, Equatable, Identifiable {
    var id: UUID
    var date: Date
    var difficulty: Difficulty
    var seconds: Double
    var mistakes: Int
    var hintsUsed: Int
    /// The hardest technique the puzzle needs.
    var hardest: Technique
    var daily: Bool
    /// The puzzle's level (`Rating.level`); missing in records from before the player rating.
    var level: Level? = nil

    /// The level the player rating counts the solve at: an old record's is guessed from its tier
    /// and hardest technique.
    var ratedLevel: Level {
        level ?? max(hardest.level, Level.levels(in: difficulty).first ?? hardest.level)
    }
}
