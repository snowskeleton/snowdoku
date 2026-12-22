import Foundation
import Observation
import SudokuCore

/// The player's way through the campaign, shared by every window and saved in `UserDefaults`.
///
/// Every chapter and step is open from the start, so a player can jump to any lesson; progress
/// only marks what's done and suggests what's next (`upNext`). A tutorial counts its puzzles as
/// their moves are found; the boss counts only when solved without hints, and a hinted solve marks
/// that puzzle used, so the next try serves a different one. Beating a chapter's boss finishes the
/// chapter (the skip). The race is optional: it keeps a best time.
@Observable @MainActor
final class CampaignProgress {
    struct State: Codable {
        /// "chapter/stepKey" of every step done.
        var completed: Set<String> = []
        /// Puzzle ids already served, by pool ("chapter/kind/member").
        var used: [String: Set<String>] = [:]
        /// Chapters finished by beating the boss before any other step (optional, so saves
        /// from before it was added still decode).
        var skipped: Set<String>? = nil
        /// Tutorial puzzles counted so far ("chapter/tutorialN").
        var tutorialSolves: [String: Int]? = nil
        /// Each chapter's race in progress, and its best finished time in seconds.
        var races: [String: Race]? = nil
        var bestRaces: [String: Double]? = nil
    }

    /// A race in progress: drills found and the time so far, penalties included.
    struct Race: Codable, Equatable {
        var found = 0
        var seconds = 0.0
    }

    /// Drills in a race.
    nonisolated static let raceLength = 10
    /// Seconds a race adds for each hint and each wrong entry.
    nonisolated static let hintPenalty = 30.0
    nonisolated static let mistakePenalty = 10.0

    private(set) var state = State()
    private let defaults = UserDefaults.standard
    private static let key = "campaign"

    init() {
        if let data = defaults.data(forKey: Self.key) {
            do { state = try JSONDecoder().decode(State.self, from: data) } catch {
                Metrics.report(SavedDataError(Self.key, error))
                // The next save replaces it; keep a copy to recover from.
                defaults.set(data, forKey: Self.key + ".unreadable")
            }
            // Steps of the older campaign (spotlights, practice, drill rounds, lessons) start over;
            // a beaten boss still finishes its chapter.
            state.completed = state.completed.filter { $0.split(separator: "/").last.map { CampaignStep(key: String($0)) != nil } ?? false }
        }
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-resetCampaign") { state = State(); save() }
        // `-campaignDone <n>`: the first n chapters finished, for screenshots and tests.
        if let i = args.firstIndex(of: "-campaignDone"), i + 1 < args.count, let n = Int(args[i + 1]) {
            state = State()
            for ch in CampaignChapter.all.prefix(n) { for s in ch.steps where s != .endless { state.completed.insert(Self.key(ch, s)) } }
            save()
        }
        // `-campaignUndo <chapterId>`: that chapter unplayed, like one added before finished chapters.
        if let i = args.firstIndex(of: "-campaignUndo"), i + 1 < args.count {
            state.completed = state.completed.filter { !$0.hasPrefix("\(args[i + 1])/") }
            save()
        }
        #endif
    }

    private func save() {
        if let data = try? JSONEncoder().encode(state) { defaults.set(data, forKey: Self.key) }
    }

    private static func key(_ ch: CampaignChapter, _ s: CampaignStep) -> String { "\(ch.id)/\(s.key)" }
    private static func poolKey(_ ch: CampaignChapter, _ s: CampaignStep) -> String {
        "\(ch.id)/\(s.kind?.rawValue ?? "")/\(ch.member(for: s)?.rawValue ?? "")"
    }

    // MARK: Queries

    func isDone(_ ch: CampaignChapter, _ s: CampaignStep) -> Bool { state.completed.contains(Self.key(ch, s)) }

    /// Finished by beating its boss.
    func isComplete(_ ch: CampaignChapter) -> Bool { isDone(ch, .boss) }

    /// Whether any step of the chapter has been played to the end.
    func hasProgress(_ ch: CampaignChapter) -> Bool {
        let prefix = "\(ch.id)/"
        return state.completed.contains { $0.hasPrefix(prefix) }
    }

    /// The steps that count toward finishing a chapter: all but the race and endless.
    static func counts(_ s: CampaignStep) -> Bool { s != .endless && s != .race }

    /// The step the chapter suggests next: the first one not done yet (endless once it's finished).
    /// Every step is open; this is only where the path points.
    func upNext(_ ch: CampaignChapter) -> CampaignStep {
        isComplete(ch) ? .endless : ch.steps.first { Self.counts($0) && !isDone(ch, $0) } ?? .boss
    }

    /// Steps done out of the steps that count.
    func fraction(_ ch: CampaignChapter) -> Double {
        if isComplete(ch) { return 1 }
        let steps = ch.steps.filter(Self.counts)
        return Double(steps.filter { isDone(ch, $0) }.count) / Double(steps.count)
    }

    var completedChapters: Int { CampaignChapter.all.filter(isComplete).count }
    var hasStarted: Bool { !state.completed.isEmpty || !state.used.isEmpty }

    /// Where Continue goes: the first unfinished step of the first unfinished chapter
    /// (endless in the last chapter once everything is done).
    var nextStep: (chapter: CampaignChapter, step: CampaignStep)? {
        guard let ch = CampaignChapter.all.first(where: { !isComplete($0) }) else {
            return CampaignChapter.all.last.map { ($0, .endless) }
        }
        return (ch, upNext(ch))
    }

    /// Tutorial puzzles counted so far (`CampaignChapter.tutorialSolves` finish it).
    func tutorialSolves(_ ch: CampaignChapter, _ i: Int) -> Int { state.tutorialSolves?[Self.key(ch, .tutorial(i))] ?? 0 }

    /// The help the tutorial's next puzzle gives. Once it's done, replays are on the player's own.
    func nextStage(_ ch: CampaignChapter, _ i: Int) -> TutorialStage { TutorialStage(solves: tutorialSolves(ch, i)) }

    /// The race in progress, if one has started, and the best finished time.
    func race(_ ch: CampaignChapter) -> Race? { state.races?[ch.id] }
    func bestRace(_ ch: CampaignChapter) -> Double? { state.bestRaces?[ch.id] }

    /// Finished by beating the boss without playing any of the chapter's other steps.
    func skippedChapter(_ ch: CampaignChapter) -> Bool { state.skipped?.contains(ch.id) ?? false }

    // MARK: Picking puzzles

    /// The step's own puzzle the first time (a tutorial's next one, in pool order: the simplest
    /// first); afterwards one not served yet (random), and once every puzzle in the pool has been
    /// served, any.
    func puzzle(_ ch: CampaignChapter, _ s: CampaignStep) -> CampaignPuzzle? {
        let pool = CampaignBank.pool(ch, s)
        guard !pool.isEmpty else { return nil }
        if s == .endless { return pool.randomElement() }
        let used = state.used[Self.poolKey(ch, s)] ?? []
        let index = if case .tutorial(let i) = s { tutorialSolves(ch, i) } else { 0 }
        let own = pool[min(index, pool.count - 1)]
        if !used.contains(own.puzzle.string) { return own }
        return pool.filter { !used.contains($0.puzzle.string) }.randomElement() ?? pool.randomElement()
    }

    // MARK: Recording

    func markUsed(_ ch: CampaignChapter, _ s: CampaignStep, id: String) {
        state.used[Self.poolKey(ch, s), default: []].insert(id)
        save()
    }

    func complete(_ ch: CampaignChapter, _ s: CampaignStep) {
        let started = ch.family.indices.contains { tutorialSolves(ch, $0) > 0 }
        if s == .boss, !isComplete(ch), !ch.steps.contains(where: { $0 != .boss && isDone(ch, $0) }), !started {
            state.skipped = (state.skipped ?? []).union([ch.id])
        }
        state.completed.insert(Self.key(ch, s))
        save()
        GameCenter.shared.reportCampaign(self)
    }

    /// Counts a tutorial puzzle whose move the player made, which is done once it has
    /// `CampaignChapter.tutorialSolves`. The last, on the player's own, counts only without a hint.
    func recordTutorial(_ ch: CampaignChapter, _ i: Int) {
        let n = tutorialSolves(ch, i) + 1
        state.tutorialSolves = (state.tutorialSolves ?? [:]).merging([Self.key(ch, .tutorial(i)): n]) { $1 }
        let done = n >= CampaignChapter.tutorialSolves && !isDone(ch, .tutorial(i))
        if done { state.completed.insert(Self.key(ch, .tutorial(i))) }
        save()
        if done { GameCenter.shared.reportCampaign(self) }
    }

    /// Starts a race over.
    func startRace(_ ch: CampaignChapter) {
        state.races = (state.races ?? [:]).merging([ch.id: Race()]) { $1 }
        save()
    }

    /// Counts a found drill of the chapter's race and its time; once the race has
    /// `raceLength`, it's over: returns the finished race and whether it's a new best.
    @discardableResult
    func recordRaceDrill(_ ch: CampaignChapter, seconds: Double) -> (race: Race, finished: Bool, best: Bool) {
        var r = race(ch) ?? Race()
        r.found += 1
        r.seconds += seconds
        let finished = r.found >= Self.raceLength
        var best = false
        if finished {
            best = bestRace(ch).map { r.seconds < $0 } ?? true
            if best { state.bestRaces = (state.bestRaces ?? [:]).merging([ch.id: r.seconds]) { $1 } }
            state.completed.insert(Self.key(ch, .race))
            state.races?[ch.id] = nil
        } else {
            state.races = (state.races ?? [:]).merging([ch.id: r]) { $1 }
        }
        save()
        return (r, finished, best)
    }
}
