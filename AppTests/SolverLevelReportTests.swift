import Foundation
import Testing
import SudokuCore
@testable import Snowdoku

/// Solve reports carry the player's solver level instead of an install ID.
@Suite struct SolverLevelReportTests {
    @Test func reportsCarryTheLevelAndNoInstallID() throws {
        let r = SolveReport(id: UUID(), appVersion: "1", platform: "iOS", day: "2026-12-06", kind: .random,
                            puzzle: String(repeating: "0", count: 81), difficulty: .easy, hardest: .pointing,
                            seconds: 100, mistakes: 0, hintsUsed: 0, moves: [], solverLevel: .hard2)
        let json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(r)) as! [String: Any]
        #expect(json["installID"] == nil)
        #expect(json["solverLevel"] as? String == "hard2")
        #expect(json["schema"] as? Int == 3)
        #expect(json["rating"] == nil, "no rating, no field")
    }

    @Test func reportsCarryARating() throws {
        var r = SolveReport(id: UUID(), appVersion: "1", platform: "iOS", day: "2026-12-06", kind: .random,
                            puzzle: String(repeating: "0", count: 81), difficulty: .easy, hardest: .pointing,
                            seconds: 100, mistakes: 0, hintsUsed: 0, moves: [], solverLevel: nil)
        r.rating = 4
        let json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(r)) as! [String: Any]
        #expect(json["rating"] as? Int == 4)
        // Reports queued by an older build (schema 2, no rating) still load.
        var old = try JSONSerialization.jsonObject(with: JSONEncoder().encode(r)) as! [String: Any]
        old["schema"] = 2
        old["rating"] = nil
        let decoded = try JSONDecoder().decode(SolveReport.self, from: JSONSerialization.data(withJSONObject: old))
        #expect(decoded.rating == nil && decoded.schema == 2)
    }

    @Test func newStatsHaveNoLevelYet() throws {
        #expect(Stats().solverLevel.level == nil)
        #expect(try JSONDecoder().decode(Stats.self, from: Data("{}".utf8)).solverLevel == SolverLevel())
    }
}
