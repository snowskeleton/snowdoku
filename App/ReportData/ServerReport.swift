import Foundation
import SudokuCore

/// A stored report as the server returns it. Like `SolveReport`, but loose: techniques and levels stay
/// strings, so a report from a newer build (with a technique this one doesn't know) still shows.
struct ServerReport: Decodable, Identifiable, Hashable {
    struct Move: Decodable, Hashable {
        var technique: String
        var seconds: Double
        var at: Double
        var mistakes: Int
        var hintLevel: Int?
        var applied: Bool
    }

    var schema: Int
    var id: String
    var appVersion: String
    var platform: String
    var day: String
    var kind: String
    var puzzle: String
    var start: String?
    var difficulty: Int
    var hardest: String
    var drillTechnique: String?
    var solverLevel: String?
    var seconds: Double
    var mistakes: Int
    var hintsUsed: Int
    var moves: [Move]
    var rating: Int?
    var channel: String?
    /// Schema 5: played in guided mode, and cells Finish filled.
    var guided: Bool?
    var autoFilled: Int?

    var difficultyName: String { Difficulty(rawValue: difficulty)?.name ?? "Difficulty \(difficulty)" }

    static func techniqueName(_ raw: String) -> String { Technique(rawValue: raw)?.name ?? raw }

    static func levelName(_ raw: String) -> String { Level(rawValue: raw)?.name ?? raw }
}
