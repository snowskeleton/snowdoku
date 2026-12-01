import Foundation
import Observation
import SudokuCore

/// Persisted form of a game.
struct GameRecord: Codable {
    var id: UUID
    var puzzle: Grid
    var solution: Grid
    var values: [UInt8]
    var notes: [UInt16]
    /// Cells whose notes are drawn centered (missing in saves from before centered notes).
    var centeredNotes: CellSet?
    /// Cells whose notes are centered or gridded by count (Auto notation).
    var autoNotes: CellSet?
    var elapsed: Double
    var mistakes: Int
    var hintsUsed: Int
    var difficulty: Difficulty
    /// A rated puzzle's level (`Rating.level`) and the level its hints work at
    /// (`Rating.techniqueLevel`). Missing for campaign games and drills, and in older saves.
    var level: Level?
    var techniqueLevel: Level?
    var hardest: Technique
    var techniques: [Technique]
    var dailyKey: String?
    var practice: Technique?
    var completed: Bool
    var drill: Drill?
    var drillState: DrillState?
    /// Moves so far and the technique each needed (missing in older saves).
    var moves: [TechniqueMove]?
    /// The campaign level or drill round this game belongs to.
    var campaign: CampaignContext?
    /// A singles drill's or lesson's question.
    var spotlight: Spotlight?
    /// The opening run of one digit (missing in older saves).
    var firstRun: FirstDigitRun?
    /// A wrong digit not yet shown or counted (`Game.unrevealed`).
    var unrevealed: Candidate?
    /// Undo and redo history, kept until the game is solved (missing in older saves).
    var undo: [BoardSnapshot]?
    var redo: [BoardSnapshot]?
    /// Every note each cell has had since it last held a digit (`Game.everNoted`; missing in older saves).
    var everNoted: [UInt16]? = nil
    /// The notes Fill added that the player hasn't touched since (`Game.filledNotes`; missing in older saves).
    var filledNotes: [UInt16]? = nil
    /// The notes the last Unfill took out, for Fill to put back (`Game.unfilledNotes`).
    var unfilledNotes: [UInt16]? = nil
    /// A puzzle the player imported (missing for every other game).
    var imported: Bool? = nil
}
