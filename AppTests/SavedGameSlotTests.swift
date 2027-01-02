import Foundation
import Testing
import SudokuCore
@testable import Snowdoku

/// Free Play keeps one unfinished game per level, so Medium 1 and Medium 2 can both be in
/// progress, and saves from when it kept one per tier move to the level they were for.
@MainActor @Suite(.serialized) struct SavedGameSlotTests {
    /// Runs `body` with no saved games, putting back whatever the app had stored before.
    func withCleanDefaults(_ body: () async throws -> Void) async rethrows {
        let d = UserDefaults.standard
        let keys = ["savedGames.v2", "lastActivity", "stats"]
        let before = keys.map { d.object(forKey: $0) }
        for k in keys { d.removeObject(forKey: k) }
        defer { for (k, v) in zip(keys, before) { if let v { d.set(v, forKey: k) } else { d.removeObject(forKey: k) } } }
        try await body()
    }

    func store() -> GameStore { GameStore(stats: StatsStore(), campaign: CampaignProgress()) }

    func record(_ level: Level) throws -> GameRecord {
        Game(try #require(PuzzleBank.random(level))).record
    }

    @Test func twoLevelsOfATierKeepTheirOwnGames() async throws {
        try await withCleanDefaults {
            let s = store()
            await s.newGame(.medium1)
            let first = try #require(s.game)
            s.leaveGame()
            await s.newGame(.medium2)
            let second = try #require(s.game)
            s.leaveGame()

            #expect(s.savedGame(.random(.medium1))?.record.id == first.id)
            #expect(s.savedGame(.random(.medium2))?.record.id == second.id)
            #expect(s.savedGames(in: .medium).map(\.record.id) == [second.id, first.id], "most recent first")

            s.continueGame(.random(.medium1))
            #expect(s.game?.id == first.id)
            #expect(s.lastActivity == .freePlayLevel(.medium1))
            s.leaveGame()
            s.continueGame(.random(.medium2))
            #expect(s.game?.id == second.id)
            s.leaveGame()

            // Another window (or a relaunch) sees both.
            let other = store()
            #expect(other.savedGames(in: .medium).count == 2)
            // A new Medium 1 game replaces only Medium 1's.
            await other.newGame(.medium1)
            #expect(other.savedGame(.random(.medium1))?.record.id != first.id)
            #expect(other.savedGame(.random(.medium2))?.record.id == second.id)
        }
    }

    /// A save encodes only its own game, so the others must come through as they were.
    @Test func savingOneGameKeepsTheOthers() async throws {
        try await withCleanDefaults {
            func stored() throws -> [String: SavedGame] {
                try JSONDecoder().decode([String: SavedGame].self, from: #require(UserDefaults.standard.data(forKey: "savedGames.v2")))
            }
            let easy = Game(try #require(PuzzleBank.random(.easy))), hard = Game(try #require(PuzzleBank.random(.hard1)))
            for g in [easy, hard] { SavedGames.store(SavedGame(record: g.record, savedAt: .now), in: g.slot.key) }
            hard.fillAllNotes()
            SavedGames.store(SavedGame(record: hard.record, savedAt: .now), in: hard.slot.key)
            #expect(Game(record: try #require(stored()[easy.slot.key]).record).values == easy.values)
            #expect(Game(record: try #require(stored()[hard.slot.key]).record).notes == hard.notes)
            SavedGames.store(nil, in: hard.slot.key)
            #expect(try Set(stored().keys) == [easy.slot.key])
        }
    }

    @Test func allPicksALevelWithNoGameInProgress() async throws {
        await withCleanDefaults {
            let s = store()
            await s.newGame(.medium1)
            await s.newGame(.medium3)
            #expect(Set(s.allLevels(.medium)) == [.medium2])
            #expect(NewGameChoice.replaced(by: .all(.medium), store: s) == nil, "All won't replace a game")
            await s.newGame(all: .medium)
            #expect(s.savedGames(in: .medium).count == 3)
            #expect(s.allLevels(.medium) == GameStore.playableLevels(.medium), "every level taken: any")
            #expect(NewGameChoice.replaced(by: .all(.medium), store: s)?.record.id == s.game?.id, "Continue: the latest")
            #expect(NewGameChoice.replaced(by: .level(.medium1), store: s)?.record.level == .medium1)
        }
    }

    @Test func tierSavesMoveToTheirLevel() throws {
        let medium = SavedGame(record: try record(.medium2), savedAt: .now)
        var old = try record(.easy)
        old.level = nil                                // saved before levels
        let easy = SavedGame(record: old, savedAt: .now)
        let impossible = SavedGame(record: try record(.impossible), savedAt: .now)
        var dailyRecord = try record(.hard1)
        dailyRecord.dailyKey = "2026-12-09"
        let daily = SavedGame(record: dailyRecord, savedAt: .now)

        let moved = SavedGames.rekeyed(["random.medium": medium, "random.easy": easy,
                                        "random.impossible": impossible, "daily": daily])
        #expect(Set(moved.keys) == [GameSlot.random(.medium2).key, GameSlot.random(.easy).key, "random.impossible", "daily.2026-12-09"])
        #expect(moved[GameSlot.random(.medium2).key]?.record.id == medium.record.id)
        #expect(moved[GameSlot.random(.easy).key]?.record.id == easy.record.id, "no level: the tier's hardest, where its hints work")
        #expect(moved["daily.2026-12-09"]?.record.id == daily.record.id)
        #expect(SavedGames.rekeyed(moved).keys.sorted() == moved.keys.sorted(), "already moved: unchanged")
    }

    /// A game saved at a level that has since been merged or moved goes to the level its puzzle belongs to now.
    @Test func gamesOfMergedLevelsAreKept() async throws {
        try await withCleanDefaults {
            var all: [String: Any] = [:]
            for (raw, level) in [("easy3", Level.medium3), ("beginner1", .beginner), ("medium3", .medium2)] {
                let data = try JSONEncoder().encode(SavedGame(record: try record(level), savedAt: .now))
                var game = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
                var r = try #require(game["record"] as? [String: Any])
                r["level"] = raw
                r["techniqueLevel"] = raw
                game["record"] = r
                all["random.\(raw)"] = game
            }
            UserDefaults.standard.set(try JSONSerialization.data(withJSONObject: all), forKey: "savedGames.v2")
            let s = store()
            for l in [Level.medium3, .beginner, .medium2] { #expect(s.savedGame(.random(l))?.title == l.name) }
            #expect(SavedGames.load().count == 3)
        }
    }

    @Test func loadingMigratesStoredSaves() async throws {
        try await withCleanDefaults {
            let medium = SavedGame(record: try record(.medium3), savedAt: .now)
            UserDefaults.standard.set(try JSONEncoder().encode(["random.medium": medium]), forKey: "savedGames.v2")
            let s = store()
            #expect(s.savedGame(.random(.medium3))?.record.id == medium.record.id)
            let stored = try JSONDecoder().decode([String: SavedGame].self,
                                                  from: try #require(UserDefaults.standard.data(forKey: "savedGames.v2")))
            #expect(Set(stored.keys) == [GameSlot.random(.medium3).key], "written back under the new key")
            // Continue from a Medium 3 activity finds it.
            s.lastActivity = .freePlayLevel(.medium3)
            guard case .resume(let r) = s.continueAction else { Issue.record("Continue should resume"); return }
            #expect(r.record.id == medium.record.id)
        }
    }
}
