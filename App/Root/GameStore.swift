import Foundation
import Observation
import SudokuCore

/// One window's game: the current puzzle, puzzle creation and its persistence.
/// Each window owns its own store, so two iPad or Mac windows can play different games.
/// Statistics are app-wide and live in `StatsStore`.
@Observable @MainActor
final class GameStore {
    var game: Game? {
        didSet {
            game?.setFocused(isWindowFocused)
            #if DEBUG && (os(macOS) || targetEnvironment(simulator))
            MoveLog.watch(game)
            #endif
        }
    }
    /// Whether this window is the one in front (macOS); the game's clock runs only then.
    var isWindowFocused = true {
        didSet { game?.setFocused(isWindowFocused) }
    }
    var isPlaying = false
    var generating: String?
    var errorMessage: String?
    /// What Continue picks up (observable here; saved in `UserDefaults` for every window).
    var lastActivity: LastActivity? = LastActivity.current {
        didSet { LastActivity.current = lastActivity }
    }

    /// Tiers offered for random games. Impossible puzzles are too rare to generate on device,
    /// so Impossible is offered only when the bundled bank has some.
    static let playable: [Difficulty] = Difficulty.allCases.filter { $0 < .impossible || PuzzleBank.hasPuzzles($0) }

    /// The levels of a tier offered for random games: like tiers, any level below Impossible can
    /// fall back to generating on device.
    static func playableLevels(_ d: Difficulty) -> [Level] {
        Level.levels(in: d).filter { $0 < .impossible || PuzzleBank.hasPuzzles($0) }
    }

    /// A level to play: `level` if it's playable, else the hardest playable one.
    static func playableLevel(_ level: Level) -> Level {
        level < .impossible || PuzzleBank.hasPuzzles(level) ? level : .master3
    }

    private let stats: StatsStore
    let campaign: CampaignProgress

    /// Unfinished games by `GameSlot.key`, as last saved by any window.
    private(set) var saved: [String: SavedGame]

    /// Restores the most recently played unfinished game. (Two windows opened on the same saved
    /// game play separate copies; whichever saves last is what Continue offers next time.)
    init(stats: StatsStore, campaign: CampaignProgress) {
        self.stats = stats
        self.campaign = campaign
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-resetGames") { SavedGames.store([:]); LastActivity.current = nil; lastActivity = nil }
        #endif
        saved = SavedGames.load()
        if let r = mostRecent?.record {
            game = Game(record: r)
            game?.pauseClock()
            #if DEBUG && (os(macOS) || targetEnvironment(simulator))
            MoveLog.watch(game)
            #endif
        }
    }

    /// The most recently played unfinished game, which Home offers to continue.
    var mostRecent: SavedGame? { saved.values.max { $0.savedAt < $1.savedAt } }

    /// The unfinished game in a slot, if there is one.
    func savedGame(_ slot: GameSlot) -> SavedGame? { saved[slot.key] }

    /// The unfinished Free Play games of a tier's levels, most recently played first.
    func savedGames(in tier: Difficulty) -> [SavedGame] {
        Level.levels(in: tier).compactMap { savedGame(.random($0)) }.sorted { $0.savedAt > $1.savedAt }
    }

    /// Saves the current game into its slot, or clears the slot once the game is finished.
    func save() {
        guard let g = game else { return }
        var all = SavedGames.load()
        if g.isComplete {
            if all[g.slot.key]?.record.id == g.id { all[g.slot.key] = nil }
        } else {
            if let old = all[g.slot.key]?.record, old.id != g.id, !old.completed { Metrics.gameAbandoned(old) }
            all[g.slot.key] = SavedGame(record: g.record, savedAt: .now)
        }
        SavedGames.store(all)
        saved = all
    }

    /// Reloads the saved games, which another window may have changed.
    func reloadSaved() { saved = SavedGames.load() }

    /// Resumes the unfinished game in a slot: the one on screen if it's that game, else the saved one.
    func continueGame(_ slot: GameSlot) {
        if let g = game, g.slot == slot, !g.isComplete, saved[slot.key].map({ $0.record.id == g.id }) ?? true {
            resume(); return
        }
        guard let s = saved[slot.key] else { return }
        game = Game(record: s.record)
        isPlaying = true
        save()
        noteActivity(slot)
    }

    private func noteActivity(_ slot: GameSlot) {
        switch slot {
        case .campaign: lastActivity = .campaign
        case .imported: lastActivity = .imported
        case .random(let l): lastActivity = .freePlayLevel(l)
        default: break
        }
    }

    func resume() {
        guard game != nil else { return }
        game?.resumeClock()
        isPlaying = true
    }

    /// Called when the board is dismissed, by the Home button or the navigation back button.
    func leaveGame() {
        game?.pauseClock()
        isPlaying = false
        save()
    }

    /// Shows why a game couldn't start, and reports it: these need data the app should have.
    private func failedToStart(_ message: String) {
        errorMessage = message
        Metrics.error(GameStartError(description: message))
    }

    func recordCompletion(_ g: Game) {
        // Drills and campaign levels start mid-solve or are hand-picked, so their times and
        // results say nothing about solving skill at a tier.
        if g.drill == nil && g.campaign == nil { stats.recordCompletion(g) }
        if g.dailyKey != nil && g.hintsUsed == 0 { GameCenter.shared.reportDaily(seconds: g.elapsed()) }
        if g.campaign != nil && g.drill == nil { recordCampaignSolve(g) }
        Metrics.gameCompleted(g)
        save()
    }

    private func start(_ p: GeneratedPuzzle, dailyKey: String? = nil, practice: Technique? = nil, imported: Bool = false) {
        game = Game(p, dailyKey: dailyKey, practice: practice, imported: imported)
        if let game { Metrics.gameStarted(game) }
        stats.recordStart(p.rating.difficulty)
        isPlaying = true
        save()
        if imported { lastActivity = .imported }
        else if dailyKey == nil && practice == nil { lastActivity = .freePlayLevel(p.rating.level) }
    }

    /// Starts a specific puzzle (used by debug/test launch arguments).
    func start(puzzle: Grid) {
        guard case .unique(let solution) = BruteForce.analyze(puzzle) else { errorMessage = "That puzzle has more than one answer."; return }
        start(GeneratedPuzzle(puzzle: puzzle, solution: solution, rating: Rater.rate(puzzle, solution: solution)))
    }

    /// Plays a puzzle the player imported, rated like any other (it goes in its own slot, so it
    /// never replaces a Free Play game). Rating a hard puzzle can take a few seconds.
    func play(imported puzzle: Grid) async {
        generating = "Rating the puzzle…"
        defer { generating = nil }
        let p = await Task.detached(priority: .userInitiated) { () -> GeneratedPuzzle? in
            guard case .unique(let solution) = BruteForce.analyze(puzzle) else { return nil }
            return GeneratedPuzzle(puzzle: puzzle, solution: solution, rating: Rater.rate(puzzle, solution: solution))
        }.value
        guard let p else { errorMessage = "That puzzle needs exactly one answer."; return }
        start(p, imported: true)
    }

    /// Serves a puzzle of `level` from the bundled bank, randomly transformed; generates one on
    /// device only if the bank has none for this level.
    func newGame(_ level: Level) async {
        if let p = PuzzleBank.random(level) { start(p); return }
        generating = "Building a \(level.name) puzzle…"
        defer { generating = nil }
        // Generation is CPU-heavy; keep it off the main actor.
        let p = await Task.detached(priority: .userInitiated) { () -> GeneratedPuzzle? in
            var rng = SystemRandomNumberGenerator()
            return Generator.generate(level: level, maxAttempts: 4000, using: &rng)
        }.value
        guard let p else { failedToStart("Couldn't build a \(level.name) puzzle. Try again."); return }
        start(p)
    }

    /// Serves a puzzle from all of a tier's levels, each level equally likely ("All Medium"). Each
    /// level keeps its own game, so it picks among the levels with no unfinished game, and replaces
    /// one only when every level has one.
    func newGame(all difficulty: Difficulty) async {
        defer { lastActivity = .freePlay(difficulty) }
        let levels = allLevels(difficulty)
        if let p = PuzzleBank.random(among: levels) { start(p); return }
        await newGame(levels.randomElement() ?? .master3)
    }

    /// The levels "All" picks from: the tier's playable levels that have no unfinished game, or
    /// all of them when every one does.
    func allLevels(_ difficulty: Difficulty) -> [Level] {
        let levels = Self.playableLevels(difficulty)
        let free = levels.filter { savedGame(.random($0)) == nil }
        return free.isEmpty ? levels : free
    }

    /// A puzzle that requires a specific technique, for practice from the technique library.
    func practice(_ technique: Technique) async {
        generating = "Finding a puzzle that needs \(technique.name)…"
        defer { generating = nil }
        let p = await Task.detached(priority: .userInitiated) { () -> GeneratedPuzzle? in
            var rng = SystemRandomNumberGenerator()
            return Generator.generate(requiring: technique, maxAttempts: 3000, using: &rng)
        }.value
        guard let p else { failedToStart("No \(technique.name) puzzle found. Try again."); return }
        start(p, practice: technique)
    }

    /// A position from the bundled drill bank where the next move is `technique`, randomly
    /// relabeled and reshuffled so repeats look fresh.
    func drill(_ technique: Technique) async {
        guard let d = DrillBank.random(for: technique) else {
            failedToStart("There are no \(technique.name) drills yet.")
            return
        }
        generating = "Setting up a \(technique.name) drill…"
        defer { generating = nil }
        let solution = await Task.detached(priority: .userInitiated) { BruteForce.solution(d.puzzle) }.value
        guard let solution else { failedToStart("That drill is broken. Try another."); return }
        // Singles drills narrow to one area so they have a definite answer (see `Spotlight`).
        let spotlight = Spotlight.supports(technique) ? Self.spotlight(d, level: .area) : nil
        game = Game(drill: d, solution: solution, spotlight: spotlight)
        if let game { Metrics.gameStarted(game) }
        isPlaying = true
        save()
    }

    // MARK: Campaign

    /// Plays a campaign step: resumes it if it's the unfinished campaign game, else serves its
    /// next puzzle (randomly transformed) or, for the drill round, a drill. `fresh` always serves a
    /// new one: a lesson question or drill stays unfinished after its move is found, so "Next
    /// question" and "Next drill" would otherwise resume the one just answered.
    func playCampaign(_ ch: CampaignChapter, _ step: CampaignStep, fresh: Bool = false) async {
        lastActivity = .campaign
        if !fresh, let s = savedGame(.campaign)?.record.campaign, s.chapter == ch.id, s.step == step {
            continueGame(.campaign); return
        }
        if step == .drills { await campaignDrill(ch); return }
        if case .lesson(let i) = step { await campaignLesson(ch, i); return }
        guard let p = campaign.puzzle(ch, step) else {
            failedToStart("This level isn't available yet.")
            return
        }
        var rng = SystemRandomNumberGenerator()
        let shown = p.transformed(by: .random(using: &rng))
        let solution = await Task.detached(priority: .userInitiated) { BruteForce.solution(shown.puzzle) }.value
        guard let solution else { failedToStart("That level is broken. Try again."); return }
        let context = CampaignContext(chapter: ch.id, step: step, puzzleID: p.puzzle.string)
        game = Game(campaign: context, puzzle: shown, solution: solution)
        if let game { Metrics.gameStarted(game) }
        isPlaying = true
        save()
    }

    /// A drill for the chapter's drill round: a random family member that has drills.
    private func campaignDrill(_ ch: CampaignChapter) async {
        let members = ch.family.filter(DrillBank.hasDrills)
        guard let t = members.randomElement(), let d = DrillBank.random(for: t) else {
            // Nothing to drill: the round is a formality.
            for _ in 0..<CampaignProgress.drillsNeeded { campaign.recordDrill(ch, clean: true) }
            await playCampaign(ch, .boss)
            return
        }
        let solution = await Task.detached(priority: .userInitiated) { BruteForce.solution(d.puzzle) }.value
        guard let solution else { failedToStart("That drill is broken. Try another."); return }
        let spotlight = ch.drillSpotlight.flatMap { Self.spotlight(d, level: $0) }
        game = Game(drill: d, solution: solution, campaign: CampaignContext(chapter: ch.id, step: .drills), spotlight: spotlight)
        if let game { Metrics.gameStarted(game) }
        isPlaying = true
        save()
    }

    /// The next question of a lesson round: a drill of the chapter's technique, spotlit at the
    /// round's level for this question.
    private func campaignLesson(_ ch: CampaignChapter, _ i: Int) async {
        let level = campaign.nextLessonLevel(ch, i)
        // The first lesson's opening questions go row, column, box when the position allows.
        let answered = campaign.lessonAnswers(ch, i)
        let kind: Geometry.HouseKind? = i == 0 && answered < 3 ? [.row, .column, .box][answered] : nil
        guard let d = DrillBank.random(for: ch.lead), let spotlight = Self.spotlight(d, level: level, prefer: kind) else {
            errorMessage = "This lesson isn't available yet."
            return
        }
        let solution = await Task.detached(priority: .userInitiated) { BruteForce.solution(d.puzzle) }.value
        guard let solution else { errorMessage = "That lesson is broken. Try again."; return }
        game = Game(drill: d, solution: solution, campaign: CampaignContext(chapter: ch.id, step: .lesson(i)), spotlight: spotlight)
        if let game { Metrics.gameStarted(game) }
        isPlaying = true
        save()
    }

    /// A spotlight on a random target of the drill, preferring one in a house of `prefer`.
    static func spotlight(_ d: Drill, level: SpotlightLevel, prefer kind: Geometry.HouseKind? = nil) -> Spotlight? {
        let targets = d.targets()
        let preferred = targets.indices.filter { i in kind.map { k in targets[i].houses.first.map { Geometry.kind($0) == k } ?? false } ?? true }
        let pool = preferred.isEmpty ? Array(targets.indices) : preferred
        guard let choice = pool.randomElement() else { return nil }
        return Spotlight.make(d.technique, level: level, targets: targets, pick: { _ in choice })
    }

    /// A campaign level is done when solved without hints; either way its puzzle has been served.
    private func recordCampaignSolve(_ g: Game) {
        guard let c = g.campaign, let ch = c.chapterInfo else { return }
        if let id = c.puzzleID { campaign.markUsed(ch, c.step, id: id) }
        if g.hintsUsed == 0 && c.step != .endless {
            if c.step == .boss && !campaign.isDone(ch, .boss) { Metrics.chapterFinished(ch.id) }
            campaign.complete(ch, c.step)
        }
    }

    /// Scores a drill of a drill round once its move is found: clean means no hint, no wrong
    /// entry and within the chapter's time limit.
    func recordCampaignDrill(_ g: Game) {
        if let c = g.campaign, case .lesson(let i) = c.step, let ch = c.chapterInfo, g.campaignDrillClean == nil {
            g.campaignDrillClean = true
            campaign.recordLesson(ch, i)
            save()
            return
        }
        guard let c = g.campaign, c.step == .drills, let ch = c.chapterInfo, g.campaignDrillClean == nil else { return }
        let clean = g.hintsUsed == 0 && g.mistakes == 0 && g.elapsed() <= CampaignProgress.drillTimeLimit(ch.lead.difficulty)
        g.campaignDrillClean = clean
        campaign.recordDrill(ch, clean: clean)
        save()
    }

    /// Where to go after a campaign game: the same step again after a hinted solve or a drill
    /// round still short, else the chapter's next unfinished step (the next chapter's first once this one is done).
    func nextCampaignStep(after g: Game) -> (chapter: CampaignChapter, step: CampaignStep)? {
        guard let c = g.campaign, let ch = c.chapterInfo else { return nil }
        if c.step == .endless { return (ch, .endless) }
        if !campaign.isDone(ch, c.step) { return (ch, c.step) }
        if !campaign.isComplete(ch) { return (ch, campaign.upNext(ch)) }
        let i = ch.index
        if campaign.isComplete(ch), i + 1 < CampaignChapter.all.count {
            let next = CampaignChapter.all[i + 1]
            return (next, next.steps.first { !campaign.isDone(next, $0) } ?? .boss)
        }
        return (ch, .endless)
    }

    /// The Play tab's Continue: what it will do, and doing it.
    enum ContinueAction {
        case resume(SavedGame)
        case campaign(CampaignChapter, CampaignStep)
        case newGame(Level)
        case newGameAll(Difficulty)
    }

    var continueAction: ContinueAction? {
        switch lastActivity {
        case .campaign:
            if let s = savedGame(.campaign) { return .resume(s) }
            if let n = campaign.nextStep { return .campaign(n.chapter, n.step) }
        case .freePlay(let d):
            if let s = savedGames(in: d).first { return .resume(s) }
            return GameStore.playable.contains(d) ? .newGameAll(d) : .newGameAll(.master)
        case .freePlayLevel(let l):
            if let s = savedGame(.random(l)) { return .resume(s) }
            return .newGame(GameStore.playableLevel(l))
        case .imported:
            if let s = savedGame(.imported) { return .resume(s) }
        case nil:
            break
        }
        // Saves from before Continue knew the last activity.
        return mostRecent.map(ContinueAction.resume)
    }

    func performContinue() async {
        switch continueAction {
        case .resume(let s): continueGame(s.record.slot)
        case .campaign(let ch, let step): await playCampaign(ch, step)
        case .newGame(let l): await newGame(l)
        case .newGameAll(let d): await newGame(all: d)
        case nil: break
        }
    }

    func daily() async {
        let key = DailySchedule.key()
        if savedGame(.daily)?.record.dailyKey == key { continueGame(.daily); return }
        let difficulty = DailySchedule.difficulty()
        let seed = DailySchedule.seed()
        // From the bank, so the day's puzzle doesn't change when the generator does.
        if let p = PuzzleBank.daily(difficulty, seed: seed) { start(p, dailyKey: key); return }
        generating = "Preparing today's puzzle…"
        defer { generating = nil }
        let p = await Task.detached(priority: .userInitiated) { () -> GeneratedPuzzle? in
            var rng = SplitMix64(seed: seed)
            let level = Level.levels(in: difficulty).randomElement(using: &rng) ?? .medium1
            return Generator.generate(level: level, maxAttempts: 4000, using: &rng)
        }.value
        guard let p else { errorMessage = "Couldn't prepare today's puzzle."; return }
        start(p, dailyKey: key)
    }

    #if DEBUG
    /// Launch arguments run once per app launch (not per window).
    private static var appliedDebugArguments = false

    /// Screenshot/test hooks: `-puzzle <81> [-prefill n [-wrong]]`, `-demo <difficulty> [hintLevel] [-arm d]`,
    /// `-drill <technique> [-hint level]`.
    func applyDebugArguments() async {
        guard !Self.appliedDebugArguments else { return }
        Self.appliedDebugArguments = true
        let args = ProcessInfo.processInfo.arguments
        func value(after flag: String) -> String? {
            args.firstIndex(of: flag).flatMap { $0 + 1 < args.count ? args[$0 + 1] : nil }
        }
        #if os(macOS)
        // The Mac sidebar mounts the Play stack late and drops a push that's already
        // pending when it appears, so let the window settle first.
        try? await Task.sleep(for: .milliseconds(500))
        #endif
        #if os(macOS) || targetEnvironment(simulator)
        if let path = value(after: "-replay") {
            await replay(path, steps: value(after: "-replaySteps").flatMap(Int.init))
            return
        }
        #endif
        if let p = value(after: "-puzzle"), let grid = Grid(p) {
            start(puzzle: grid)
            if let n = value(after: "-prefill").flatMap(Int.init) {
                game?.debugPrefill(leaving: n, wrong: args.contains("-wrong"), ones: args.contains("-leaveOnes"))
            }
            if args.contains("-allNotes") { game?.debugNoteEverything() }
            return
        }
        if let id = value(after: "-campaign"), let ch = CampaignChapter.named(id) {
            let step = args.firstIndex(of: "-campaign").flatMap { $0 + 2 < args.count ? CampaignStep(key: args[$0 + 2]) : nil } ?? .spotlight(0)
            await playCampaign(ch, step)
            if let n = value(after: "-prefill").flatMap(Int.init) { game?.debugPrefill(leaving: n, wrong: false, ones: args.contains("-leaveOnes")) }
            if let level = value(after: "-hint").flatMap(Int.init) {
                for _ in 0...level { game?.requestHint() }
            }
            return
        }
        if let raw = value(after: "-drill"), let t = Technique(rawValue: raw) {
            await drill(t)
            if let level = value(after: "-hint").flatMap(Int.init) {
                for _ in 0...level { game?.requestHint() }
            }
            return
        }
        // A level (`medium3`) or a tier (`hard`, its highest level).
        guard let name = value(after: "-demo"),
              let level = Level(rawValue: name) ?? Difficulty.allCases.first(where: { $0.name.lowercased() == name }).map(Level.highest) else { return }
        await newGame(level)
        guard let g = game else { return }
        g.fillNotes()
        g.selected = g.values.firstIndex(of: 0)
        if let digit = value(after: "-arm").flatMap(Int.init) {
            g.selected = nil
            g.tapDigit(digit, small: false)
        }
        if let i = args.firstIndex(of: "-demo"), i + 2 < args.count, let level = Int(args[i + 2]) {
            for _ in 0...level { g.requestHint() }
        }
    }
    #endif
}
