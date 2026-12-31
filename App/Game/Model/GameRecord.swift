import Foundation
import Observation
import SudokuCore

/// Persisted form of a game.
struct GameRecord: Codable {
    var id: UUID
    var puzzle: Grid
    var solution: Grid
    /// The starting position and everything done since: the board, undo and redo, mistakes and
    /// hints (`Journal`).
    var journal: Journal
    var elapsed: Double
    var difficulty: Difficulty
    /// A rated puzzle's level (`Rating.level`) and the level its hints work at
    /// (`Rating.techniqueLevel`). Missing for campaign games and drills.
    var level: Level?
    var techniqueLevel: Level?
    var hardest: Technique
    var techniques: [Technique]
    var dailyKey: String?
    var practice: Technique?
    var completed: Bool
    var drill: Drill?
    var drillState: DrillState?
    /// Moves so far and the technique each needed.
    var moves: [TechniqueMove]?
    /// The campaign level or drill round this game belongs to.
    var campaign: CampaignContext?
    /// A singles drill's or lesson's question.
    var spotlight: Spotlight?
    /// The opening run of one digit.
    var firstRun: FirstDigitRun?
    /// A wrong digit not yet shown or counted (`Game.unrevealed`).
    var unrevealed: Candidate?
    /// A puzzle the player imported (missing for every other game).
    var imported: Bool? = nil
    /// The player's cell colors (`Game.highlights`), missing when there are none.
    var highlights: [UInt8]? = nil
    /// Guided mode is on (`Game.guided`), and was on at some point (`Game.wasGuided`). Missing when not.
    var guided: Bool? = nil
    var wasGuided: Bool? = nil
    /// Cells a move has been recorded for (`Game.credited`), missing when none. Older saves work
    /// it out from the board.
    var credited: [Int]? = nil
    /// The move being worked on (`Game.Segment`): when it began, and the mistakes and hint level so far.
    var currentMove: CurrentMove? = nil

    struct CurrentMove: Codable {
        var start: Double
        var mistakes: Int
        var hintLevel: Int?
    }
}
