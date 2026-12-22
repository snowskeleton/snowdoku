import Foundation
import Observation
import SudokuCore

/// App-wide statistics, shared by every window.
@Observable @MainActor
final class StatsStore {
    private(set) var stats = Stats()
    private let defaults = UserDefaults.standard
    /// Uploads solve reports for crowd-sourced difficulty grading.
    let reports = ReportUploader.shared

    init() {
        if let data = defaults.data(forKey: "stats") {
            do { stats = try JSONDecoder().decode(Stats.self, from: data) } catch {
                Metrics.report(SavedDataError("stats", error))
                // The next save replaces it; keep a copy to recover from.
                defaults.set(data, forKey: "stats.unreadable")
            }
        }
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-sampleStats") { stats = Self.sample() }
        #endif
        // Whatever an earlier run left queued.
        Task { [reports] in await reports.upload() }
    }

    /// The app is leaving the screen: send what's queued while there's time.
    func uploadReports() { reports.uploadInBackground() }

    var isEmpty: Bool { stats.started.isEmpty && stats.dailyCompleted.isEmpty && stats.skills.isEmpty }
    var dailyDone: Bool { stats.dailyCompleted.contains(DailySchedule.key()) }

    func recordStart(_ difficulty: Difficulty) {
        stats.started[difficulty, default: 0] += 1
        save()
    }

    func recordCompletion(_ g: Game) {
        let d = g.difficulty
        let t = g.elapsed()
        stats.completed[d, default: 0] += 1
        stats.totalTime[d, default: 0] += t
        if g.hintsUsed == 0 { stats.bestTime[d] = min(stats.bestTime[d] ?? .infinity, t) }
        stats.solves.append(SolveRecord(id: g.id, date: .now, difficulty: d, seconds: t, mistakes: g.mistakes,
                                        hintsUsed: g.hintsUsed, hardest: g.hardest, daily: g.dailyKey != nil))
        if let key = g.dailyKey, !stats.dailyCompleted.contains(key) {
            stats.dailyCompleted.insert(key)
            let yesterday = DailySchedule.key(for: .now.addingTimeInterval(-86_400))
            stats.streak = stats.lastDaily == yesterday ? stats.streak + 1 : 1
            stats.lastDaily = key
        }
        save()
        GameCenter.shared.reportStats(self)
    }

    /// The player placed every copy of a digit before any other digit, note or hint (Free Play and
    /// dailies; drills and campaign levels start mid-solve).
    func recordDigitFirst(_ digit: Int) {
        guard !stats.digitsFirst.contains(digit) else { return }
        stats.digitsFirst.insert(digit)
        save()
        GameCenter.shared.reportStats(self)
    }

    /// A drill's move was made (any drill but a lesson question).
    func recordDrill(_ technique: Technique) {
        guard !stats.drilled.contains(technique) else { return }
        stats.drilled.insert(technique)
        save()
        GameCenter.shared.reportStats(self)
    }

    /// Adds a finished game's (or found drill's) moves to the technique skills and, for a Free Play,
    /// daily, practice or imported game, to the solver level, and queues its solve report with the
    /// level from before it counted. Each game counts once. A guided game (`Game.wasGuided`) counts
    /// for neither, but its report still goes: its guided moves say the answer was shown.
    func recordMoves(_ g: Game) async {
        guard !g.movesRecorded else { return }
        g.movesRecorded = true
        let moves = await g.finishedMoves()
        guard !moves.isEmpty else { return }
        let counts = !g.wasGuided
        if counts { for m in moves where m.technique != .bruteForce { stats.skills[m.technique, default: TechniqueSkill()].add(m) } }
        let levelBefore = stats.solverLevel.level
        // Drills and lessons start mid-solve, and campaign games are hand-picked for a technique.
        if counts && g.drill == nil && g.campaign == nil && g.isComplete {
            stats.solverLevel.record(seconds: g.elapsed(),
                                     moves: moves.map { .init(technique: $0.technique, unaided: $0.unaided) })
        }
        save()
        let report = SolveReport(g, moves: moves, solverLevel: levelBefore)
        sentReports[g.id] = report
        reports.enqueue(report)
        await reports.upload()
    }

    /// Reports made this run, so a rating given after the upload can follow it. The server keeps
    /// one row per game and takes the rating from a report it already has.
    private var sentReports: [UUID: SolveReport] = [:]

    /// The player rated a finished game. Before its report is made, the report picks the rating up
    /// from the game; after, the report is queued again with it (replacing it if still pending).
    func recordRating(_ g: Game, stars: Int) {
        guard (1...5).contains(stars), g.rating != stars else { return }
        g.rating = stars
        guard var report = sentReports[g.id] else { return }
        report.rating = stars
        sentReports[g.id] = report
        reports.enqueue(report)
        Task { [reports] in await reports.upload() }
    }

    #if DEBUG
    /// Made-up history for screenshots (`-sampleStats`); never saved.
    private static func sample() -> Stats {
        var s = Stats()
        var rng = SystemRandomNumberGenerator()
        let tiers: [(Difficulty, Double, [Technique])] = [
            (.easy, 300, [.hiddenSingleBox, .nakedSingle]),
            (.medium, 520, [.pointing, .claiming, .nakedPair]),
            (.hard, 900, [.hiddenPair, .xWing, .nakedTriple]),
            (.expert, 1500, [.xyWing, .skyscraper, .simpleColoring]),
        ]
        for day in (0..<120).reversed() {
            let date = Date.now.addingTimeInterval(-Double(day) * 86_400)
            // A current streak worth showing (the last two weeks), then a missed day or two now and then.
            if day < 14 || Int.random(in: 0..<10, using: &rng) < 7 { s.dailyCompleted.insert(DailySchedule.key(for: date)) }
            for _ in 0..<Int.random(in: 0...1, using: &rng) {
                let (d, base, techniques) = tiers.randomElement(using: &rng)!
                let progress = 1 - 0.35 * Double(120 - day) / 120
                let seconds = base * progress * Double.random(in: 0.75...1.3, using: &rng)
                let hints = Int.random(in: 0..<5, using: &rng) == 0 ? Int.random(in: 1...3, using: &rng) : 0
                s.solves.append(SolveRecord(id: UUID(), date: date, difficulty: d, seconds: seconds,
                                            mistakes: Int.random(in: 0...2, using: &rng), hintsUsed: hints,
                                            hardest: techniques.randomElement(using: &rng)!, daily: false))
                s.started[d, default: 0] += 1
                s.completed[d, default: 0] += 1
                s.totalTime[d, default: 0] += seconds
                if hints == 0 { s.bestTime[d] = min(s.bestTime[d] ?? .infinity, seconds) }
            }
        }
        for d in [Difficulty.easy, .hard, .expert] { s.started[d, default: 0] += Int.random(in: 1...6, using: &rng) }
        // Strong on the basics, shakier the harder the technique.
        let skilled: [(Technique, Int, Double)] = [
            (.fullHouse, 200, 0.99), (.hiddenSingleBox, 900, 0.97), (.hiddenSingleLine, 400, 0.92),
            (.nakedSingle, 600, 0.9), (.pointing, 120, 0.85), (.claiming, 60, 0.6), (.nakedPair, 50, 0.8),
            (.hiddenPair, 25, 0.45), (.xWing, 12, 0.5), (.xyWing, 8, 0.25), (.skyscraper, 6, 0.7),
        ]
        for (t, n, rate) in skilled {
            for _ in 0..<n {
                let ok = Double.random(in: 0..<1, using: &rng) < rate
                s.skills[t, default: TechniqueSkill()].add(TechniqueMove(
                    technique: t, seconds: Double(t.score) / 4 * Double.random(in: 0.5...2, using: &rng), at: 0,
                    mistakes: ok ? 0 : Int.random(in: 0...1, using: &rng), hintLevel: ok ? nil : 2, applied: false))
            }
        }
        return s
    }
    #endif

    private func save() {
        if let data = try? JSONEncoder().encode(stats) { defaults.set(data, forKey: "stats") }
    }
}
