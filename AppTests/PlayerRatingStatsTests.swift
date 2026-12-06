import Foundation
import Testing
import SudokuCore
@testable import Snowdoku

/// Solve reports carry the player rating instead of an install ID.
@Suite struct PlayerRatingStatsTests {
    @Test func reportsCarryTheRatingAndNoInstallID() throws {
        let r = SolveReport(id: UUID(), appVersion: "1", platform: "iOS", day: "2026-12-06", kind: .random,
                            puzzle: String(repeating: "0", count: 81), difficulty: .easy, hardest: .pointing,
                            seconds: 100, mistakes: 0, hintsUsed: 0, moves: [], playerRating: 1234)
        let json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(r)) as! [String: Any]
        #expect(json["installID"] == nil)
        #expect(json["playerRating"] as? Int == 1234)
        #expect(json["schema"] as? Int == 2)
    }

    @Test func newStatsStartAtTheStartingRating() throws {
        #expect(Stats().rating == .start)
        let decoded = try JSONDecoder().decode(Stats.self, from: Data("{}".utf8))
        #expect(decoded.rating == .start)
    }
}
