import SudokuCore

/// Where an unfinished game is kept: one per Free Play level (Medium 1 and Medium 2 each keep
/// their own) and per daily (yesterday's can still be finished after today's begins), plus practice puzzles, drills, the campaign and an imported puzzle.
/// Starting a game replaces only the game in its own slot.
enum GameSlot: Hashable {
    case random(Level)
    /// A daily, by its day (`DailySchedule.key`).
    case daily(String)
    case practice, drill, campaign, imported

    var key: String {
        switch self {
        case .random(let l): "random.\(l.rawValue)"
        case .daily(let day): "daily.\(day)"
        case .practice: "practice"
        case .drill: "drill"
        case .campaign: "campaign"
        case .imported: "imported"
        }
    }
}

extension GameSlot {
    /// A game with no level (saved before levels existed) counts as its tier's hardest level,
    /// the level its hints work at.
    init(campaign: Bool, drill: Bool, practice: Technique?, dailyKey: String?, imported: Bool, difficulty: Difficulty, level: Level?) {
        if campaign { self = .campaign }
        else if imported { self = .imported }
        else if drill { self = .drill }
        else if practice != nil { self = .practice }
        else if let dailyKey { self = .daily(dailyKey) }
        else { self = .random(level ?? Level.highest(in: difficulty)) }
    }
}

extension GameRecord {
    var slot: GameSlot {
        GameSlot(campaign: campaign != nil, drill: drill != nil, practice: practice, dailyKey: dailyKey, imported: imported ?? false, difficulty: difficulty, level: level)
    }
}

extension Game {
    var slot: GameSlot {
        GameSlot(campaign: campaign != nil, drill: drill != nil, practice: practice, dailyKey: dailyKey, imported: imported, difficulty: difficulty, level: level)
    }
}
