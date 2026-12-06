import Foundation
import Testing
import SudokuCore
@testable import Snowdoku

/// The player rating kept in `Stats`, and the solve reports that carry it instead of an install ID.
@Suite struct PlayerRatingStatsTests {
    static func solve(_ d: Difficulty, _ hardest: Technique, seconds: Double, hints: Int = 0, level: Level? = nil) -> SolveRecord {
        SolveRecord(id: UUID(), date: .now, difficulty: d, seconds: seconds, mistakes: 0, hintsUsed: hints,
                    hardest: hardest, daily: false, level: level)
    }

    /// Stats saved before the rating existed get one from their solves.
    @Test func backFillsFromSolves() throws {
        var old = Stats()
        old.solves = [Self.solve(.hard, .xyWing, seconds: 500), Self.solve(.hard, .swordfish, seconds: 600)]
        var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(old)) as! [String: Any]
        json["rating"] = nil
        let loaded = try JSONDecoder().decode(Stats.self, from: JSONSerialization.data(withJSONObject: json))
        #expect(loaded.rating.games == 2)
        #expect(loaded.rating.elo > PlayerRating.start.elo)
        #expect(loaded.rating == Stats.rating(replaying: old.solves))
    }

    /// An old record's level is guessed from its hardest technique and tier.
    @Test func ratedLevelOfOldRecords() {
        #expect(Self.solve(.hard, .xWing, seconds: 1).ratedLevel == .hard1)
        #expect(Self.solve(.medium, .swordfish, seconds: 1).ratedLevel == .hard3)
        #expect(Self.solve(.medium, .xWing, seconds: 1, level: .medium4).ratedLevel == .medium4)
    }

    @Test func reportsCarryTheRatingAndNoInstallID() throws {
        let r = SolveReport(id: UUID(), appVersion: "1", platform: "iOS", day: "2026-12-06", kind: .random,
                            puzzle: String(repeating: "0", count: 81), difficulty: .easy, hardest: .pointing,
                            seconds: 100, mistakes: 0, hintsUsed: 0, moves: [], playerRating: 42)
        let json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(r)) as! [String: Any]
        #expect(json["installID"] == nil)
        #expect(json["playerRating"] as? Int == 42)
        #expect(json["schema"] as? Int == 2)
    }
}
