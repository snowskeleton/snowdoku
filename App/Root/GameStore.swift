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
    /// Bumped whenever a game is put on screen, also in place of another, so the window shows the board.
    private(set) var opened = 0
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
            game?.hold(.left)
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
        let slot = g.slot.key, old = SavedGames.load()[slot]?.record
        if g.isComplete {
            saved = old?.id == g.id ? SavedGames.store(nil, in: slot) : SavedGames.load()
        } else {
            if let old, old.id != g.id, !old.completed { Metrics.gameAbandoned(old) }
            saved = SavedGames.store(SavedGame(record: g.record, savedAt: .now), in: slot)
        }
    }

    /// Reloads the saved games, which another window may have changed.
    func reloadSaved() { saved = SavedGames.load() }

    /// Resumes the unfinished game in a slot: the one on screen if it's that game, else the saved one.
    func continueGame(_ slot: GameSlot) {
        if let g = game, g.slot == slot, !g.isComplete, saved[slot.key].map({ $0.record.id == g.id }) ?? true {
            resume(); return
        }
        guard let s = saved[slot.key] else { return }
        show(Game(record: s.record))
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
        guard let game else { return }
        game.returnToBoard()
        isPlaying = true
        opened += 1
    }

    /// Puts a game on screen, saving the one it takes over from.
    private func show(_ g: Game) {
        if isPlaying {
            finishFilling()
            game?.pauseClock()
            save()
        }
        game = g
        isPlaying = true
        opened += 1
        save()
    }

    /// The player moves on while Finish is still filling the board: the game is finished all the same.
    private func finishFilling() {
        guard let g = game, g.autoCompleting else { return }
        g.finishNow()
        recordCompletion(g)
    }

    /// Called when the board is dismissed, by the Home button or the navigation back button.
    func leaveGame() {
        finishFilling()
        game?.finishDeal()
        game?.hold(.left)
        isPlaying = false
        save()
    }

    /// Shows why a game couldn't start, and reports it: these need data the app should have.
    private func failedToStart(_ message: String) {
        errorMessage = message
        Metrics.error(GameStartError(description: message))
    }

    /// Records a finished game, once. A daily solved before counts for nothing more: the player knows its answer.
    func recordCompletion(_ g: Game) {
        guard !g.completionRecorded else { return }
        g.completionRecorded = true
        g.isRepeat = g.dailyKey.map(stats.stats.dailyCompleted.contains) ?? false
        // Drills and campaign levels start mid-solve or are hand-picked, so their times and
        // results say nothing about solving skill at a tier. A guided game was the guide's solve:
        // it counts nowhere (its metrics and solve report still go out, marked).
        if g.drill == nil && g.campaign == nil && !g.wasGuided && !g.isRepeat { stats.recordCompletion(g) }
        // The leaderboard is the current day's, so a daily finished after its day has no place on it.
        if g.dailyKey == DailySchedule.key() && g.hintsUsed == 0 && !g.wasGuided && !g.isRepeat { GameCenter.shared.reportDaily(seconds: g.elapsed()) }
        if g.campaign != nil && g.drill == nil { recordCampaignSolve(g) }
        if g.drill == nil && !g.isRepeat { Task { await stats.recordMoves(g) } }
        Metrics.gameCompleted(g)
        save()
    }

    private func start(_ p: GeneratedPuzzle, dailyKey: String? = nil, practice: Technique? = nil, imported: Bool = false) {
        let g = Game(p, dailyKey: dailyKey, practice: practice, imported: imported)
        Metrics.gameStarted(g)
        if dailyKey.map(stats.stats.dailyCompleted.contains) != true { stats.recordStart(p.rating.difficulty) }
        deal(g)
        show(g)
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
        start(Game(drill: d, solution: solution, spotlight: spotlight))
    }

    // MARK: Campaign

    /// Plays a campaign step: resumes it if it's the unfinished campaign game, else serves its
    /// next puzzle (randomly transformed): a tutorial's next puzzle, a race's next drill (a new
    /// race unless one is under way), or a boss or endless puzzle. `fresh` always serves a new one:
    /// a tutorial puzzle or race drill stays unfinished after its move is found, so "Next" would
    /// otherwise resume the one just found.
    func playCampaign(_ ch: CampaignChapter, _ step: CampaignStep, fresh: Bool = false) async {
        lastActivity = .campaign
        if !fresh, let s = savedGame(.campaign)?.record.campaign, s.chapter == ch.id, s.step == step {
            continueGame(.campaign); return
        }
        switch step {
        case .tutorial(let i): await campaignTutorial(ch, i)
        case .race:
            // Starting the race from the chapter (not "Next") starts it over.
            if !fresh || campaign.race(ch) == nil { campaign.startRace(ch) }
            await campaignRaceDrill(ch)
        case .boss, .endless: await campaignPuzzle(ch, step)
        case .retired: break
        }
    }

    /// A boss or endless puzzle, from the givens.
    private func campaignPuzzle(_ ch: CampaignChapter, _ step: CampaignStep) async {
        guard let p = campaign.puzzle(ch, step) else {
            failedToStart("This level isn't available yet.")
            return
        }
        var rng = SystemRandomNumberGenerator()
        let shown = p.transformed(by: .random(using: &rng))
        let solution = await Task.detached(priority: .userInitiated) { BruteForce.solution(shown.puzzle) }.value
        guard let solution else { failedToStart("That level is broken. Try again."); return }
        let context = CampaignContext(chapter: ch.id, step: step, puzzleID: p.puzzle.string)
        start(Game(campaign: context, puzzle: shown, solution: solution))
    }

    /// A tutorial's next puzzle, with the help its stage gives: a spotlight puzzle that opens with
    /// the technique, played like a drill (it ends with the move). A singles chapter asks a
    /// question about a drill instead, narrower the earlier the stage.
    private func campaignTutorial(_ ch: CampaignChapter, _ i: Int) async {
        let step = CampaignStep.tutorial(i)
        let stage = campaign.nextStage(ch, i)
        guard let member = ch.member(for: step) else { return }
        if ch.asksQuestions {
            guard let d = DrillBank.random(for: member), let spotlight = Self.spotlight(d, level: ch.questionLevel(stage)) else {
                failedToStart("This tutorial isn't available yet.")
                return
            }
            let solution = await Task.detached(priority: .userInitiated) { BruteForce.solution(d.puzzle) }.value
            guard let solution else { failedToStart("That tutorial is broken. Try again."); return }
            let context = CampaignContext(chapter: ch.id, step: step, stage: stage)
            start(Game(drill: d, solution: solution, campaign: context, spotlight: spotlight))
            return
        }
        guard let p = campaign.puzzle(ch, step), let values = p.values, let candidates = p.candidates else {
            failedToStart("This tutorial isn't available yet.")
            return
        }
        var rng = SystemRandomNumberGenerator()
        let d = Drill(technique: member, puzzle: p.puzzle, values: values, candidates: candidates)
            .transformed(by: .random(using: &rng))
        let solution = await Task.detached(priority: .userInitiated) { BruteForce.solution(d.puzzle) }.value
        guard let solution else { failedToStart("That tutorial is broken. Try again."); return }
        let context = CampaignContext(chapter: ch.id, step: step, puzzleID: p.puzzle.string, stage: stage)
        start(Game(drill: d, solution: solution, campaign: context))
    }

    /// The race's next drill: a random family member that has drills.
    private func campaignRaceDrill(_ ch: CampaignChapter) async {
        guard let t = ch.family.filter(DrillBank.hasDrills).randomElement(), let d = DrillBank.random(for: t) else {
            failedToStart("This race isn't available yet.")
            return
        }
        let solution = await Task.detached(priority: .userInitiated) { BruteForce.solution(d.puzzle) }.value
        guard let solution else { failedToStart("That drill is broken. Try another."); return }
        let spotlight = ch.raceSpotlight.flatMap { Self.spotlight(d, level: $0) }
        start(Game(drill: d, solution: solution, campaign: CampaignContext(chapter: ch.id, step: .race), spotlight: spotlight))
    }

    private func start(_ g: Game) {
        Metrics.gameStarted(g)
        deal(g)
        show(g)
    }

    /// Has a new game's givens arrive one by one. Not a drill's or a tutorial's: those start in the
    /// middle of a solve, come one after another, and a race is timed.
    private func deal(_ g: Game) {
        guard g.drill == nil, Deal.isOn else { return }
        g.deal = Deal(.givens, g.givenNumbers)
    }

    /// A spotlight on a random target of the drill.
    static func spotlight(_ d: Drill, level: SpotlightLevel) -> Spotlight? {
        let targets = d.targets()
        guard let choice = targets.indices.randomElement() else { return nil }
        return Spotlight.make(d.technique, level: level, targets: targets, pick: { _ in choice })
    }

    /// A boss is done when solved without hints or the guide; either way its puzzle has been served.
    private func recordCampaignSolve(_ g: Game) {
        guard let c = g.campaign, let ch = c.chapterInfo, c.step == .boss || c.step == .endless else { return }
        if let id = c.puzzleID { campaign.markUsed(ch, c.step, id: id) }
        if g.hintsUsed == 0 && !g.wasGuided && c.step == .boss {
            if !campaign.isDone(ch, .boss) { Metrics.chapterFinished(ch.id) }
            campaign.complete(ch, .boss)
        }
    }

    /// Counts a tutorial puzzle or race drill once its move is found. A tutorial puzzle counts
    /// unless it was the one on the player's own and needed a hint; a race drill adds its time,
    /// with a penalty for each hint and wrong entry.
    func recordCampaignDrill(_ g: Game) {
        guard let c = g.campaign, let ch = c.chapterInfo, g.campaignResult == nil else { return }
        switch c.step {
        case .tutorial(let i):
            if let id = c.puzzleID { campaign.markUsed(ch, c.step, id: id) }
            let counted = c.stage != .alone || g.hintsUsed == 0
            if counted { campaign.recordTutorial(ch, i) }
            g.campaignResult = .tutorial(counted: counted)
        case .race:
            let penalty = Double(g.hintsUsed) * CampaignProgress.hintPenalty + Double(g.mistakes) * CampaignProgress.mistakePenalty
            let r = campaign.recordRaceDrill(ch, seconds: g.elapsed() + penalty)
            g.campaignResult = .race(r.race, finished: r.finished, best: r.best, penalty: penalty)
        default:
            return
        }
        save()
    }

    /// Whether a solved campaign game leaves its step still to do: a boss solved with hints or the guide, or a
    /// tutorial's last puzzle whose move took a hint. Hints taken after the move don't matter.
    func needsRetry(_ g: Game) -> Bool {
        guard let c = g.campaign, let ch = c.chapterInfo, !campaign.isDone(ch, c.step) else { return false }
        switch c.step {
        case .boss: return g.hintsUsed > 0 || g.wasGuided
        case .tutorial:
            if case .tutorial(let counted) = g.campaignResult { return !counted }
            return c.stage == .alone && g.hintsUsed > 0
        default: return false
        }
    }

    /// Where to go after a campaign game: the same step again after a hinted solve or a drill
    /// round still short, else the chapter's next unfinished step (once this one is done, the next unfinished chapter's).
    func nextCampaignStep(after g: Game) -> (chapter: CampaignChapter, step: CampaignStep)? {
        guard let c = g.campaign, let ch = c.chapterInfo else { return nil }
        if c.step == .endless || c.step == .race { return (ch, c.step) }
        if !campaign.isDone(ch, c.step) { return (ch, c.step) }
        if !campaign.isComplete(ch) { return (ch, campaign.upNext(ch)) }
        let later = CampaignChapter.all.dropFirst(ch.index + 1), all = CampaignChapter.all
        if let next = later.first(where: { !campaign.isComplete($0) }) ?? all.first(where: { !campaign.isComplete($0) }) {
            return (next, campaign.upNext(next))
        }
        return (ch, .endless)
    }

    /// The unfinished game that Next puzzle goes back to after `g` instead of replacing it: Open Play's at the
    /// same level, after a daily, a practice puzzle or an import.
    func unfinished(after g: Game) -> SavedGame? {
        playsWholeTier(after: g) || g.drill != nil || g.campaign != nil ? nil : savedGame(.random(nextLevel(after: g)))
    }

    /// Next puzzle after a finished game that's neither a drill nor the campaign's.
    func nextPuzzle(after g: Game) async {
        if playsWholeTier(after: g) { await newGame(all: g.difficulty); return }
        if let s = unfinished(after: g) { continueGame(s.record.slot); return }
        await newGame(nextLevel(after: g))
    }

    /// After an "All" game, another from the whole tier.
    private func playsWholeTier(after g: Game) -> Bool {
        lastActivity == .freePlay(g.difficulty) && g.dailyKey == nil && g.practice == nil
    }

    private func nextLevel(after g: Game) -> Level { Self.playableLevel(g.level ?? Level.highest(in: g.difficulty)) }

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

    /// The Play tab's Start, for a player the introduction found new to sudoku or a bit rusty: their
    /// first lesson or an easy game. Continue replaces it once they've started something, and
    /// the first finished puzzle (a daily, say) ends it.
    var startAction: ContinueAction? {
        guard continueAction == nil, stats.stats.completed.values.allSatisfy({ $0 == 0 }) else { return nil }
        return start(for: OnboardingLevel.current())
    }

    func start(for level: OnboardingLevel?) -> ContinueAction? {
        switch level {
        case .new: campaign.nextStep.map { .campaign($0.chapter, $0.step) }
        case .familiar: .newGame(.easy1)
        case .expert, nil: nil
        }
    }

    func performContinue() async { await perform(continueAction) }

    func perform(_ action: ContinueAction?) async {
        switch action {
        case .resume(let s): continueGame(s.record.slot)
        case .campaign(let ch, let step): await playCampaign(ch, step)
        case .newGame(let l): await newGame(l)
        case .newGameAll(let d): await newGame(all: d)
        case nil: break
        }
    }

    /// Yesterday's daily, left unfinished when the day changed: it can still be finished.
    var yesterdaysDaily: SavedGame? { savedGame(.daily(Self.yesterday)) }
    private static var yesterday: String { DailySchedule.key(for: .now.addingTimeInterval(-86_400)) }

    /// Unfinished dailies from before yesterday make way when today's starts.
    private func dropOldDailies() {
        var all = SavedGames.load()
        for (k, s) in all {
            guard let day = s.record.dailyKey, case .daily = s.record.slot, day < Self.yesterday else { continue }
            Metrics.gameAbandoned(s.record)
            all[k] = nil
        }
        SavedGames.store(all)
        saved = all
    }

    func daily() async {
        let key = DailySchedule.key()
        if savedGame(.daily(key)) != nil { continueGame(.daily(key)); return }
        dropOldDailies()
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

    /// Screenshot/test hooks: `-puzzle <81> [-prefill n [-wrong]] [-guided [moves] [-guidedTo technique]]`, `-demo <difficulty> [hintLevel] [-arm d | -cycleDigits ms]`,
    /// `-drill <technique> [-hint level]`. `-guided` turns guided mode on, and follows it `moves` moves in.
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
            // A board set up further along is there at once.
            if !Set(args).isDisjoint(with: ["-prefill", "-allNotes", "-guided"]) { game?.finishDeal() }
            if let n = value(after: "-prefill").flatMap(Int.init) {
                game?.debugPrefill(leaving: n, wrong: args.contains("-wrong"), ones: args.contains("-leaveOnes"))
            }
            if args.contains("-allNotes") { game?.debugNoteEverything() }
            if args.contains("-guided") {
                game?.setGuided(true)
                if let n = value(after: "-guided").flatMap(Int.init) { await game?.debugFollowGuide(n) }
                if let t = value(after: "-guidedTo") { await game?.debugFollowGuide(3000, until: t) }
            }
            return
        }
        if let id = value(after: "-campaign"), let ch = CampaignChapter.named(id) {
            let step = args.firstIndex(of: "-campaign").flatMap { $0 + 2 < args.count ? CampaignStep(key: args[$0 + 2]) : nil } ?? .tutorial(0)
            await playCampaign(ch, step)
            game?.finishDeal()
            if let n = value(after: "-prefill").flatMap(Int.init) { game?.debugPrefill(leaving: n, wrong: false, ones: args.contains("-leaveOnes")) }
            if let level = value(after: "-hint").flatMap(Int.init) {
                for _ in 0...level { game?.requestHint(); await game?.planned() }
            }
            return
        }
        if let raw = value(after: "-drill"), let t = Technique(rawValue: raw) {
            await drill(t)
            if let level = value(after: "-hint").flatMap(Int.init) {
                for _ in 0...level { game?.requestHint(); await game?.planned() }
            }
            return
        }
        // A level (`medium3`) or a tier (`hard`, its highest level).
        guard let name = value(after: "-demo"),
              let level = Level(rawValue: name) ?? Difficulty.allCases.first(where: { $0.name.lowercased() == name }).map(Level.highest) else { return }
        await newGame(level)
        guard let g = game else { return }
        g.finishDeal()
        g.fillNotes()
        g.selected = g.values.firstIndex(of: 0)
        if let digit = value(after: "-arm").flatMap(Int.init) {
            g.selected = nil
            g.tapDigit(digit, small: false)
        }
        // Profiling: `-cycleDigits <ms>` arms 1…9 in turn, forever, to load the glass highlights.
        if let ms = value(after: "-cycleDigits").flatMap(Int.init) {
            g.selected = nil
            Task { @MainActor in
                var d = 1
                while true {
                    try? await Task.sleep(for: .milliseconds(ms))
                    g.tapDigit(d, small: false)
                    d = d % 9 + 1
                }
            }
        }
        if let i = args.firstIndex(of: "-demo"), i + 2 < args.count, let level = Int(args[i + 2]) {
            for _ in 0...level { g.requestHint(); await g.planned() }
        }
    }
    #endif
}
