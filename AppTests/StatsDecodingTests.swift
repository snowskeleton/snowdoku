import Foundation
import Testing
import SudokuCore
@testable import Snowdoku

/// Saved statistics with one entry this build can't read (a technique renamed or removed, a newer
/// build's tier) keep everything else.
@Suite struct StatsDecodingTests {
    func sample() -> Stats {
        var s = Stats()
        s.started = [.easy: 3, .hard: 1]
        s.completed = [.easy: 2]
        s.solves = [
            SolveRecord(id: UUID(), date: Date(timeIntervalSince1970: 1), difficulty: .easy, seconds: 100, mistakes: 0, hintsUsed: 0, hardest: .nakedSingle, daily: false),
            SolveRecord(id: UUID(), date: Date(timeIntervalSince1970: 2), difficulty: .hard, seconds: 900, mistakes: 1, hintsUsed: 0, hardest: .xWing, daily: true),
        ]
        s.skills = [.xWing: TechniqueSkill(moves: 4, unaided: 3), .pointing: TechniqueSkill(moves: 9, unaided: 9)]
        s.drilled = [.xWing, .pointing]
        s.digitsFirst = [5]
        return s
    }

    /// The saved JSON with every "xWing" (a technique name, as a key or a value) renamed to one this
    /// build doesn't know.
    func withUnknownTechnique(_ s: Stats) throws -> Data {
        let json = String(decoding: try JSONEncoder().encode(s), as: UTF8.self)
        return Data(json.replacingOccurrences(of: "\"xWing\"", with: "\"retiredTechnique\"").utf8)
    }

    @Test func roundTrips() throws {
        let s = sample()
        #expect(try JSONDecoder().decode(Stats.self, from: JSONEncoder().encode(s)) == s)
    }

    @Test func anUnknownTechniqueDropsOnlyItsOwnEntries() throws {
        let s = try JSONDecoder().decode(Stats.self, from: withUnknownTechnique(sample()))
        #expect(s.solves.map(\.hardest) == [.nakedSingle])
        #expect(s.skills == [.pointing: TechniqueSkill(moves: 9, unaided: 9)])
        #expect(s.drilled == [.pointing])
        #expect(s.started == [.easy: 3, .hard: 1])
        #expect(s.digitsFirst == [5])
    }

    @Test func anUnknownTierDropsOnlyItsCounts() throws {
        var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(sample())) as! [String: Any]
        // Tiers are saved as [tier, count, tier, count, …].
        json["started"] = [Difficulty.easy.rawValue, 3, 99, 7]
        let s = try JSONDecoder().decode(Stats.self, from: JSONSerialization.data(withJSONObject: json))
        #expect(s.started == [.easy: 3])
        #expect(s.solves.count == 2)
    }
}
