import Foundation
import Testing
import SudokuCore
@testable import Snowdoku

/// What finishing, leaving and moving on from a game does: what counts, and which game comes next.
@MainActor @Suite(.serialized) struct GameStoreTests {
    /// Runs `body` with nothing saved, putting back whatever the app had stored before.
    func withCleanDefaults(_ body: () async throws -> Void) async rethrows {
        UserDefaults.standard.setVolatileDomain(["smartEntry": true, "autoRemoveNotes": true, "delayMistakes": true, "autoComplete": true,
                                                 "autoCompleteThreshold": 15], forName: UserDefaults.argumentDomain)
        let d = UserDefaults.standard
        let keys = ["savedGames.v2", "savedGames.v2.unreadable", "lastActivity", "stats", "campaign"]
        let before = keys.map { d.object(forKey: $0) }
        for k in keys { d.removeObject(forKey: k) }
        defer { for (k, v) in zip(keys, before) { if let v { d.set(v, forKey: k) } else { d.removeObject(forKey: k) } } }
        try await body()
    }

    func store(_ stats: StatsStore = StatsStore(), _ campaign: CampaignProgress = CampaignProgress()) -> GameStore {
        GameStore(stats: stats, campaign: campaign)
    }

    func solve(_ g: Game, leaving n: Int = 0) {
        for c in (0..<81).filter({ g.values[$0] == 0 }).dropLast(n) { g.place(g.solution[c], at: c) }
    }

    static func day(_ ago: Int) -> String { DailySchedule.key(for: .now.addingTimeInterval(-86_400 * Double(ago))) }

    // MARK: Dailies

    @Test func aSolvedDailyCountsOnce() async throws {
        try await withCleanDefaults {
            let stats = StatsStore(), s = store(stats)
            for again in [false, true] {
                await s.daily()
                let g = try #require(s.game)
                solve(g)
                s.recordCompletion(g)
                s.recordCompletion(g)
                #expect(g.isComplete && g.isRepeat == again)
                s.leaveGame()
            }
            #expect(stats.stats.completed.values.reduce(0, +) == 1 && stats.stats.started.values.reduce(0, +) == 1)
            #expect(stats.stats.solves.count == 1)
        }
    }

    /// Finished after its day is over, a daily still carries the streak on, and it has its own slot.
    @Test func yesterdaysDailyCanStillBeFinished() async throws {
        try await withCleanDefaults {
            var old = Stats()
            old.dailyCompleted = Set((2...6).map(Self.day))
            UserDefaults.standard.set(try JSONEncoder().encode(old), forKey: "stats")
            @MainActor func saved(_ ago: Int) throws -> SavedGame {
                SavedGame(record: Game(try #require(PuzzleBank.random(.easy)), dailyKey: Self.day(ago)).record, savedAt: .now)
            }
            // Yesterday's, saved under the one key dailies used to share, and one too old to keep.
            SavedGames.store(["daily": try saved(1), "daily.\(Self.day(3))": try saved(3)])
            let stats = StatsStore(), s = store(stats)
            let unfinished = try #require(s.yesterdaysDaily)
            await s.daily()
            #expect(s.game?.dailyKey == Self.day(0))
            s.leaveGame()
            #expect(s.yesterdaysDaily?.record.id == unfinished.record.id, "today's doesn't replace it")
            #expect(s.savedGame(.daily(Self.day(3))) == nil)
            s.continueGame(unfinished.record.slot)
            let g = try #require(s.game)
            solve(g)
            s.recordCompletion(g)
            #expect(DailyStreaks.current(stats.stats.dailyCompleted) == 6)
            #expect(s.yesterdaysDaily == nil)
        }
    }

    // MARK: Moving on

    @Test func nextPuzzleGoesBackToAnUnfinishedGame() async throws {
        try await withCleanDefaults {
            let s = store()
            await s.newGame(.medium3)
            let first = try #require(s.game)
            s.leaveGame()
            let daily = Game(try #require(PuzzleBank.random(.medium3)), dailyKey: Self.day(0))
            #expect(s.unfinished(after: daily)?.record.id == first.id)
            await s.nextPuzzle(after: daily)
            #expect(s.game?.id == first.id)
            solve(first)
            solve(try #require(s.game))
            s.recordCompletion(try #require(s.game))
            await s.nextPuzzle(after: try #require(s.game))
            #expect(s.game?.id != first.id && s.game?.level == .medium3)
        }
    }

    /// A drill started while a game is on the board (iPad and Mac): the game is kept, the board shows.
    @Test func aDrillOverAGameShowsTheBoardAndKeepsTheGame() async throws {
        try await withCleanDefaults {
            let s = store()
            await s.newGame(.easy)
            let g = try #require(s.game), opened = s.opened
            await s.drill(.xWing)
            #expect(s.isPlaying && s.opened > opened && s.game?.drill != nil)
            #expect(s.savedGame(g.slot)?.record.id == g.id)
        }
    }

    @Test func leavingWhileFinishFillsCountsTheGame() async throws {
        try await withCleanDefaults {
            let stats = StatsStore(), s = store(stats)
            await s.newGame(.easy)
            let g = try #require(s.game)
            solve(g, leaving: 6)
            let run = Task { await g.autoComplete(animated: true) }
            while !g.autoCompleting { await Task.yield() }
            s.leaveGame()
            #expect(g.isComplete && stats.stats.completed[.easy] == 1 && s.savedGame(g.slot) == nil)
            await run.value
            #expect(stats.stats.completed[.easy] == 1)
        }
    }

    @Test func oneUnreadableSaveLosesOnlyThatGame() async throws {
        try await withCleanDefaults {
            let s = store()
            for l in [Level.easy, .medium1, .hard1] { await s.newGame(l); s.leaveGame() }
            let data = try #require(UserDefaults.standard.data(forKey: "savedGames.v2"))
            var all = try #require(try JSONSerialization.jsonObject(with: data) as? [String: [String: Any]])
            var record = try #require(all[GameSlot.random(.easy).key]?["record"] as? [String: Any])
            record["hardest"] = "aTechniqueFromANewerVersion"
            all[GameSlot.random(.easy).key]?["record"] = record
            let damaged = try JSONSerialization.data(withJSONObject: all)
            UserDefaults.standard.set(damaged, forKey: "savedGames.v2")
            #expect(Set(SavedGames.load().keys) == [GameSlot.random(.medium1).key, GameSlot.random(.hard1).key])
            #expect(UserDefaults.standard.data(forKey: "savedGames.v2.unreadable") == damaged, "a copy is kept")
        }
    }

    // MARK: Campaign

    @Test func aGuidedBossDoesntFinishTheChapter() async throws {
        try await withCleanDefaults {
            let campaign = CampaignProgress(), s = store(StatsStore(), campaign)
            let ch = CampaignChapter.all[0]
            await s.playCampaign(ch, .boss)
            let g = try #require(s.game)
            g.setGuided(true)
            solve(g)
            s.recordCompletion(g)
            #expect(g.isComplete && !campaign.isComplete(ch) && s.needsRetry(g))
            #expect(s.nextCampaignStep(after: g)?.step == .boss)
            await s.playCampaign(ch, .boss, fresh: true)
            #expect(s.game?.campaign?.puzzleID != g.campaign?.puzzleID, "a different one")
        }
    }

    @Test func nextChapterSkipsFinishedOnes() async throws {
        try await withCleanDefaults {
            let campaign = CampaignProgress(), s = store(StatsStore(), campaign)
            let all = CampaignChapter.all
            campaign.complete(all[1], .boss)
            await s.playCampaign(all[0], .boss)
            let g = try #require(s.game)
            solve(g)
            s.recordCompletion(g)
            #expect(!s.needsRetry(g))
            let next = try #require(s.nextCampaignStep(after: g))
            #expect(next.chapter.id == all[2].id && next.step == campaign.upNext(all[2]))
        }
    }

    /// The move was found and counted; a hint while solving on doesn't take that back.
    @Test func aTutorialThatCountedNeedsNoRetry() async throws {
        try await withCleanDefaults {
            let s = store()
            let ch = CampaignChapter.all.first { !$0.asksQuestions }!
            await s.playCampaign(ch, .tutorial(0))
            let g = try #require(s.game)
            while g.drillTargets.isEmpty { try await Task.sleep(for: .milliseconds(5)) }
            repeat { g.requestHint() } while g.hint.map { $0.level != .answer } ?? false
            g.applyHint()
            s.recordCampaignDrill(g)
            solve(g)
            #expect(g.isComplete && g.campaignResult == .tutorial(counted: true) && !s.needsRetry(g))
        }
    }
}
