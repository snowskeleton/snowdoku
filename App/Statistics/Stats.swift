import SudokuCore

/// Lifetime statistics, persisted as JSON in UserDefaults.
struct Stats: Codable, Equatable {
    var started: [Difficulty: Int] = [:]
    var completed: [Difficulty: Int] = [:]
    var bestTime: [Difficulty: Double] = [:]
    var totalTime: [Difficulty: Double] = [:]
    /// Daily keys (UTC dates, `DailySchedule.key`) that were solved.
    var dailyCompleted: Set<String> = []
    var streak = 0
    var lastDaily: String?
    /// Every finished game, oldest first. Only games finished since this was added are here.
    var solves: [SolveRecord] = []
    /// How the player does on each technique, from the moves that needed it (drills included).
    var skills: [Technique: TechniqueSkill] = [:]
    /// Techniques with at least one drill done (library or campaign), for Game Center.
    var drilled: Set<Technique> = []
    /// Digits whose every missing copy the player placed first in a puzzle they then solved without
    /// hints (Game Center's hidden "first" achievements).
    var digitsFirst: Set<Int> = []
    /// The player's skill, from their Free Play, daily, practice and imported solves (`SolverLevel`).
    var solverLevel = SolverLevel()

    init() {}

    /// Missing keys fall back to their defaults, so stats saved by older versions still load, and an
    /// entry this build can't read is dropped on its own (`decodeEach`).
    init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        started = try c.decodeEach([Difficulty: Int].self, forKey: .started)
        completed = try c.decodeEach([Difficulty: Int].self, forKey: .completed)
        bestTime = try c.decodeEach([Difficulty: Double].self, forKey: .bestTime)
        totalTime = try c.decodeEach([Difficulty: Double].self, forKey: .totalTime)
        dailyCompleted = try c.decodeEach(Set<String>.self, forKey: .dailyCompleted)
        streak = try c.decodeIfPresent(Int.self, forKey: .streak) ?? 0
        lastDaily = try c.decodeIfPresent(String.self, forKey: .lastDaily)
        solves = try c.decodeEach([SolveRecord].self, forKey: .solves)
        skills = try c.decodeEach([Technique: TechniqueSkill].self, forKey: .skills)
        drilled = try c.decodeEach(Set<Technique>.self, forKey: .drilled)
        digitsFirst = try c.decodeEach(Set<Int>.self, forKey: .digitsFirst)
        do { solverLevel = try c.decodeIfPresent(SolverLevel.self, forKey: .solverLevel) ?? SolverLevel() } catch {
            Metrics.report(SavedDataError("stats.solverLevel", error))
            solverLevel = SolverLevel()
        }
    }
}
