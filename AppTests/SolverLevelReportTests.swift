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
        #expect(json["schema"] as? Int == 2)
    }

    @Test func newStatsHaveNoLevelYet() throws {
        #expect(Stats().solverLevel.level == nil)
        #expect(try JSONDecoder().decode(Stats.self, from: Data("{}".utf8)).solverLevel == SolverLevel())
    }
}
