import Foundation
import SudokuCore

/// What a finished game (or found drill) tells us about how hard its techniques are, queued in
/// `ReportQueue` for a future server that grades difficulty from everyone's solves. Anonymous:
/// nothing identifies the player or the install. The server weighs a solve by the player's skill
/// (`solverLevel`), worked out on the device.
struct SolveReport: Codable, Identifiable, Equatable {
    enum Kind: String, Codable { case random, daily, practice, drill }

    /// Bump when the fields change, so the server can read old reports.
    static let schema = 6

    var schema = SolveReport.schema
    /// The game's ID, so a report uploaded twice is counted once.
    var id: UUID
    var appVersion: String
    var platform: String
    /// UTC day the game was finished (`DailySchedule.key`); no time of day.
    var day: String
    var kind: Kind
    /// The givens as played (bank puzzles are served transformed; ratings are transform-invariant).
    var puzzle: String
    /// A drill's starting position, givens and filled cells.
    var start: String?
    var difficulty: Difficulty
    var hardest: Technique
    var drillTechnique: Technique?
    var seconds: Double
    var mistakes: Int
    var hintsUsed: Int
    /// Each with the cell it filled, as an index into `puzzle` (schema 6).
    var moves: [TechniqueMove]
    /// The player's level (`SolverLevel.level`) from before this game counted; nil until they have
    /// enough clean solves.
    var solverLevel: Level?
    /// The player's 1–5 star rating of the puzzle from the completion card, nil if they gave none
    /// (schema 3). Sent again with the rating when it comes after the first upload.
    var rating: Int? = nil
    /// Which build sent it (`BuildChannel`): "debug", "testflight", "app_store" or "unknown"
    /// (schema 4), so the developer's own Debug-build reports can be told from players'.
    var channel: String? = nil
    /// Guided mode was on at some point (`Game.wasGuided`), so every move was shown its answer
    /// (schema 5).
    var guided: Bool? = nil
    /// Cells Finish filled, which have no moves (schema 5).
    var autoFilled: Int? = nil
}

extension SolveReport {
    @MainActor
    init(_ g: Game, moves: [TechniqueMove], solverLevel: Level?) {
        let kind: Kind = g.drill != nil ? .drill : g.dailyKey != nil ? .daily : g.practice != nil ? .practice : .random
        self.init(id: g.id,
                  appVersion: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?",
                  platform: Self.platform, day: DailySchedule.key(), kind: kind, puzzle: g.puzzle.string,
                  start: g.drill?.values.string, difficulty: g.difficulty, hardest: g.hardest,
                  drillTechnique: g.drill?.technique, seconds: g.elapsed(), mistakes: g.mistakes,
                  hintsUsed: g.hintsUsed, moves: moves, solverLevel: solverLevel, rating: g.rating,
                  channel: BuildChannel.current, guided: g.wasGuided, autoFilled: g.autoFilled)
    }

    private static var platform: String {
        #if os(macOS)
        "macOS"
        #else
        "iOS"
        #endif
    }
}
