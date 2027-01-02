import Foundation
import Observation
import SudokuCore
// Not all of SwiftUI: its `Grid` would clash with the engine's.
import func SwiftUI.withAnimation

/// A game on screen: the puzzle, its journal (the board and everything done to it, `Journal`),
/// what the player has selected or armed, and the game's own rules on top of the board's:
/// mistakes, spotlight questions, drills, hints, auto-complete and move tracking.
///
/// Every change to the board is a `Command` that `BoardRules` turns into an action and the
/// journal records (`perform`). Undo and redo are journal entries too. The input methods below
/// (`tapCell`, `tapDigit`, drags, keys) work out which command a gesture means.
@Observable @MainActor
final class Game {
    let id: UUID
    /// The puzzle as the player sees it: Shuffle (`shuffle`) can turn, mirror or relabel it.
    private(set) var puzzle: Grid
    private(set) var solution: Grid
    private(set) var givens: CellSet
    let difficulty: Difficulty
    /// A rated puzzle's level (`Rating.level`); nil for campaign games and drills.
    let level: Level?
    /// The level hints work at: the smallest technique set that solves the puzzle, so a hint
    /// never needs a technique the puzzle doesn't (`Rating.techniqueLevel`).
    let techniqueLevel: Level?
    let hardest: Technique
    let techniques: [Technique]
    let dailyKey: String?
    let practice: Technique?
    /// A puzzle the player brought in from a photo, a screenshot or text (`ImportView`).
    private(set) var imported = false
    /// The introduction's board (`OnboardingLesson`). It teaches the app as it comes, so it's played
    /// with the default entry settings, whatever the player's own are.
    private(set) var isOnboarding = false
    /// The part of the introduction's board its current step is about.
    var focus: BoardFocus?
    /// Set for a technique drill: a mid-solve position whose next move is the drill's technique.
    let drill: Drill?
    /// Set for a campaign game (a tutorial puzzle, a race drill, a boss or endless puzzle).
    let campaign: CampaignContext?
    var drillState: DrillState = .searching { didSet { traceSet("setDrillState", ["state": drillState.rawValue]) } }
    /// In a campaign tutorial or race: what finding the move counted for (set once it's found).
    var campaignResult: CampaignResult?
    /// A guided tutorial puzzle's move (`TutorialStage.guided`), drawn on the board until it's found.
    private(set) var guide: Step?
    /// Every instance of the drill's technique in the starting position, computed in the background.
    private(set) var drillTargets: [Step] = []
    /// In a singles drill or tutorial: the part of the board the question is about. Moves outside it
    /// are ignored, and a move inside it that isn't the answer bounces back with `coach` feedback.
    let spotlight: Spotlight?
    /// The coaching card over the controls: a spotlight's intro, or why a move wasn't the answer.
    var coach: Coach? { didSet { if coach == nil { traceSet("closeCoach") } } }

    // MARK: Guided solve (not part of the board)

    /// Guided mode is on (the game menu): the guide (`GuidedSolve`) shows the next move, arms its
    /// digit, and the player makes the entry.
    private(set) var guided = false
    /// Guided mode was on at some point. The game then stays out of the statistics, Game Center
    /// and the campaign, but its report and metrics still go out, marked.
    private(set) var wasGuided = false
    /// The move the guide is showing: nil with guided mode off, once the puzzle is solved, and while
    /// the next one is being worked out (`isPlanning`).
    private(set) var guidedMove: GuideMove?
    /// The move on the guide's card: the one it's showing, or the last one while the next is worked out,
    /// so the card stays put.
    private(set) var guideCardMove: GuideMove?
    /// The taps and drags that carry it out (`GuidedSolve.gestures`), with the player's settings.
    private(set) var guidedGestures: [[Int]] = []
    /// Counts the guide's moves: a move part done is still the same one, so its drawing stays put.
    private(set) var guidedMoveCount = 0
    /// The move places a digit on the smart pad that Smart Entry can't prove: a tap would only add
    /// the note, so the player holds the cell instead.
    private(set) var guidedHold = false
    /// Plans the guide's moves.
    private var planner = GuidedSolve()
    /// The planner as it was at each step of the board's history (`Journal.cursor`), before it read
    /// that board: undo and redo put it back, so the guide shows the move it showed then.
    private var guideHistory: [Int: GuidedSolve] = [:]
    /// The next move (the guide's, or a hint) is being worked out in the background (`plan`).
    private(set) var isPlanning = false
    private var planning: Task<Void, Never>?
    /// The player put the guide's card away to reach the pads; the header's Guide button brings it back.
    var guideCardHidden = false

    // MARK: Board

    /// The starting position and everything done since: the board, undo, and what the rules
    /// need to know about the past (`Journal`). The only board state there is.
    private(set) var journal: Journal
    var values: [UInt8] { journal.values }
    var notes: [DigitMask] { journal.notes }
    var mistakes: Int { journal.mistakes }
    var hintsUsed: Int { journal.hintsUsed }
    /// Bumped by everything that goes in the journal.
    var revision: Int { journal.count }
    /// What a save has to keep up with: the game is saved when any of it changes (`GameView`).
    struct Unsaved: Equatable {
        /// Every edit, notes too, adds to the journal; digits placed by other means change `values`.
        var revision: Int, values: [UInt8], highlights: [UInt8]
        /// A drag's later cells join its first one's entry, and More on a hint adds none.
        var isStroking: Bool, hint: HintLevel?
    }
    var unsaved: Unsaved { Unsaved(revision: revision, values: values, highlights: highlights, isStroking: isStroking, hint: hint?.level) }
    var canUndo: Bool { journal.canUndo }
    var canRedo: Bool { journal.canRedo }
    /// Whether Fill would now take back its notes instead of filling.
    var canUnfill: Bool { journal.canUnfill }
    /// The Fill key's symbol: a filled grid to fill, an empty one to take the notes back out.
    var fillSymbol: String { canUnfill ? "square.grid.3x3" : "square.grid.3x3.middle.filled" }

    /// Numbers arriving on the board, until they're all there: a new game's givens, or Fill's notes.
    /// The views take no input meanwhile, and the clock waits.
    var deal: Deal?

    /// Puts every number in place.
    func finishDeal() {
        guard deal != nil else { return }
        deal = nil
        release(.dealing)
    }

    /// The givens, as `Deal` takes them.
    var givenNumbers: [Candidate] { givens.map { Candidate($0, value($0)) } }

    /// Runs a fill from the player's menu, dealing the notes it adds.
    func dealNotes(_ fill: () -> Void) {
        let before = notes
        fill()
        guard Deal.isOn else { return }
        let added = (0..<81).flatMap { c in Mask.digits(notes[c] & ~before[c]).map { Candidate(c, $0) } }
        if !added.isEmpty { deal = Deal(.notes, added) }
    }

    // MARK: Input state (not part of the board, never undone)

    /// The selected cell. Setting it (to anything) ends a multi-selection.
    var selected: Int? { didSet { multiSelection = CellSet(); traceSet("setSelected", ["cell": selected ?? -1]) } }
    /// Two or more cells selected by dragging with nothing armed (`selected` is the first of them).
    /// Pad digits, Erase and the note-style switch then apply to all of them at once.
    private(set) var multiSelection = CellSet()

    /// The player's own cell colors (`HighlightColor` raw values, 0 = none).
    private(set) var highlights = Array(repeating: UInt8(0), count: 81)
    /// While set, board taps and drags paint cells with this brush instead of entering digits.
    var highlighting: HighlightBrush? {
        didSet {
            guard highlighting != oldValue else { return }
            if highlighting != nil { selected = nil; armed = nil; lastDigit = nil }
            traceSet("setHighlighting", ["brush": Int(highlighting?.value ?? 0), "on": highlighting != nil])
        }
    }
    func highlight(_ c: Int) -> HighlightColor? { HighlightColor(rawValue: highlights[c]) }
    /// Every selected cell: the multi-selection, else the selected cell.
    var selectedCells: [Int] { multiSelection.isEmpty ? (selected.map { [$0] } ?? []) : multiSelection.array }
    var armed: ArmedDigit? {
        didSet { traceSet("setArmed", armed.map { ["digit": $0.digit, "small": $0.small, "kind": $0.kind.rawValue] } ?? [:]) }
    }
    /// One-pad layout: what the pad enters.
    var padMode = PadMode.digits {
        // An armed digit follows the switch, so it keeps applying what the pad now shows.
        didSet {
            if let a = armed { armed = ArmedDigit(digit: a.digit, mode: EntryInterpreter.onePad(padMode, Prefs.noteNotation)) }
            if padMode != .digits { lastNoteMode = padMode }
            traceSet("setPadMode", ["mode": "\(padMode)"])
        }
    }
    /// With Smart Entry on, the pad is one set of big digits that enter notes, and Smart Entry turns
    /// an earned note into a digit: no Digits / Notes switch, no notes pad. The same in every game,
    /// drills and lessons included. Views read the setting through `@AppStorage`.
    var usesSmartPad: Bool { isOnboarding || Prefs.smartEntry }
    /// What decides a key's entry mode, with the current settings (`EntryInterpreter`).
    var entryContext: EntryInterpreter.Context {
        EntryInterpreter.Context(style: EntryStyle(smartEntry: usesSmartPad, layout: Prefs.padLayout), padMode: padMode, notation: Prefs.noteNotation)
    }
    /// The kind of a note no key picked a style for: Fill's, a hint's, Shift-click's.
    private var newNoteKind: NoteKind { EntryInterpreter.noteKind(in: entryContext) }
    /// The note mode a long-press switches back to from Digits.
    private var lastNoteMode = PadMode.notes
    /// Counts long-press mode switches, for their haptic.
    private(set) var entryModeSwitches = 0
    /// Digit just entered via a selected cell; keeps matching digits highlighted after the selection clears.
    var lastDigit: Int?
    /// Last selected cell, so arrow keys continue from it after the selection clears.
    private var lastCell: Int?

    // MARK: Game state

    private(set) var isComplete: Bool
    var hint: HintSession? {
        didSet {
            if let h = hint { lastHint = RememberedHint(session: h, values: values, notes: notes) }
            traceSet(hint == nil ? "closeHint" : "setHint", ["level": hint.map { $0.level.rawValue } ?? -1])
        }
    }
    /// The last hint shown and the board it was shown on, so reopening it picks up where the player
    /// left off: free while the board is unchanged, at the same level if the same step comes back.
    private var lastHint: RememberedHint?
    /// True when the rest of the puzzle is obvious and the player may finish it with one tap.
    private(set) var canAutoComplete = false
    private(set) var autoCompleting = false
    /// What Finish still has to fill, and whether it has filled anything (its action has begun).
    private var toFill: [Candidate] = []
    private var filledAny = false
    /// Per-cell flash counters: bumping one makes that cell flash on and fade out. Each cell has its
    /// own so overlapping flashes (auto-complete's quick fills) fade independently.
    private(set) var flashes = Array(repeating: 0, count: 81)
    /// Bumped each time a digit is completed (for the haptic).
    private(set) var digitsCompleted = 0
    /// Bumped each time a spotlight bounces a move (for the haptic and the shake).
    private(set) var attempts = 0
    /// Bumped each time typo protection refuses a move (for the haptic).
    private(set) var refusals = 0
    /// A digit the chosen mistake mode would mark (`Prefs.delayMistakes`): a wrong digit with Check
    /// against solution, one that repeats in a row, column or box with Rule conflicts. It isn't
    /// shown or counted until the player's next move, which it stops. Changing that cell first
    /// (a correction) lets it go uncounted.
    private(set) var unrevealed: Candidate?
    /// The digit a move was stopped for.
    private(set) var revealed: Candidate?

    private var accumulated: Double
    private var resumedAt: Date?

    /// Every move so far and the technique it needed (see `TechniqueMove`).
    private(set) var moves: [TechniqueMove]
    /// The move being worked on: since the last correct digit. Its technique is worked out when
    /// it ends, from the cell the player filled.
    private struct Segment {
        var start: Double
        var mistakes = 0
        var hintLevel: HintLevel?
        /// The correct digits when the move began (wrong ones blanked).
        var values: [UInt8]
        /// In a drill, the drill's technique.
        var drill: Technique?
    }
    private var segment: Segment?
    /// Correct digits on the board, givens included.
    private var progress = 0
    /// Moves whose technique is still being computed.
    private var pendingMoves: [Task<Void, Never>] = []
    /// This session's shuffles, so a move whose technique was still being computed when the board was
    /// shuffled gets its cell on the new board.
    private var shuffles: [GridTransform] = []
    /// Cells a move has been recorded for. A correct digit taken out and put back is no new move.
    private var credited = Set<Int>()
    /// Set once the moves have gone to the statistics, so they're counted once.
    var movesRecorded = false
    /// Set once the finished game has been recorded (`GameStore.recordCompletion`).
    var completionRecorded = false
    /// A daily that was already solved when this game finished, so it counted for nothing.
    var isRepeat = false
    /// The player's 1–5 star rating from the completion card, if they gave one. Not saved.
    var rating: Int?
    /// The player's opening run of one digit, for Game Center's hidden "first" achievements.
    private var firstRun: FirstDigitRun?
    /// The digit whose every missing copy the player placed before any other digit, note or hint.
    /// Set the moment the run is done; the puzzle needn't be finished.
    var digitFirst: Int? { firstRun?.done == true ? firstRun?.digit : nil }

    // MARK: Starting

    private init(id: UUID, puzzle: Grid, solution: Grid, givens: CellSet, difficulty: Difficulty, level: Level?,
                 techniqueLevel: Level?, hardest: Technique, techniques: [Technique], dailyKey: String?, practice: Technique?,
                 drill: Drill?, campaign: CampaignContext?, spotlight: Spotlight?, journal: Journal) {
        self.id = id
        self.puzzle = puzzle
        self.solution = solution
        self.givens = givens
        self.difficulty = difficulty
        self.level = level
        self.techniqueLevel = techniqueLevel
        self.hardest = hardest
        self.techniques = techniques
        self.dailyKey = dailyKey
        self.practice = practice
        self.drill = drill
        self.campaign = campaign
        self.spotlight = spotlight
        self.journal = journal
        isComplete = false
        accumulated = 0
        resumedAt = Date.now
        moves = []
    }

    convenience init(_ p: GeneratedPuzzle, dailyKey: String? = nil, practice: Technique? = nil, imported: Bool = false) {
        self.init(id: UUID(), puzzle: p.puzzle, solution: p.solution, givens: CellSet((0..<81).filter { p.puzzle[$0] != 0 }),
                  difficulty: p.rating.difficulty, level: p.rating.level, techniqueLevel: p.rating.techniqueLevel,
                  hardest: p.rating.hardest, techniques: p.rating.techniques, dailyKey: dailyKey, practice: practice,
                  drill: nil, campaign: nil, spotlight: nil, journal: Journal(values: p.puzzle.cells))
        self.imported = imported
        refreshAutoComplete()
        startTracking()
    }

    /// The introduction's board: `puzzle` played with the default settings, in no statistics.
    convenience init(onboarding puzzle: Grid, solution: Grid) {
        self.init(id: UUID(), puzzle: puzzle, solution: solution, givens: CellSet((0..<81).filter { puzzle[$0] != 0 }),
                  difficulty: .beginner, level: .beginner1, techniqueLevel: .beginner3, hardest: .nakedSingle, techniques: [],
                  dailyKey: nil, practice: nil, drill: nil, campaign: nil, spotlight: nil, journal: Journal(values: puzzle.cells))
        isOnboarding = true
        startTracking()
    }

    /// Starts a campaign puzzle (already transformed), mid-solve with notes when it has them.
    convenience init(campaign c: CampaignContext, puzzle p: CampaignPuzzle, solution: Grid) {
        let ch = c.chapterInfo
        self.init(id: UUID(), puzzle: p.puzzle, solution: solution, givens: p.givens, difficulty: ch?.lead.difficulty ?? .easy,
                  level: nil, techniqueLevel: nil, hardest: ch?.lead ?? .nakedSingle, techniques: ch?.family ?? [],
                  dailyKey: nil, practice: nil, drill: nil, campaign: c, spotlight: nil,
                  journal: Journal(values: (p.values ?? p.puzzle).cells, notes: p.candidates))
        refreshAutoComplete()
        startTracking()
    }

    /// Starts a drill. `tracking` is false for the static examples on technique pages.
    convenience init(drill d: Drill, solution: Grid, tracking: Bool = true, campaign c: CampaignContext? = nil, spotlight sp: Spotlight? = nil) {
        // Hints find the drill's move: it's the next one at its technique's level.
        self.init(id: UUID(), puzzle: d.puzzle, solution: solution, givens: d.givens, difficulty: d.technique.difficulty,
                  level: nil, techniqueLevel: d.technique.level, hardest: d.technique, techniques: [d.technique],
                  dailyKey: nil, practice: d.technique, drill: d, campaign: c, spotlight: sp,
                  journal: Journal(values: d.values.cells, notes: d.showsNotes ? d.candidates : nil))
        refreshAutoComplete()
        if sp != nil {
            // Singles are cheap to find, and a spotlight needs its answers before the first tap.
            drillTargets = d.targets()
            prepareSpotlight()
            prepareTutorial()
        }
        if tracking { if sp == nil { loadDrillTargets() }; startTracking() }
    }

    convenience init(record r: GameRecord) {
        self.init(id: r.id, puzzle: r.puzzle, solution: r.solution, givens: CellSet((0..<81).filter { r.puzzle[$0] != 0 }),
                  difficulty: r.difficulty, level: r.level, techniqueLevel: r.techniqueLevel, hardest: r.hardest,
                  techniques: r.techniques, dailyKey: r.dailyKey, practice: r.practice, drill: r.drill, campaign: r.campaign,
                  spotlight: r.spotlight, journal: r.journal)
        imported = r.imported ?? false
        drillState = r.drillState ?? .searching
        isComplete = r.completed
        accumulated = r.elapsed
        resumedAt = r.completed ? nil : Date.now
        moves = r.moves ?? []
        // Saves from before `credited` have every correct digit the player placed.
        credited = Set(r.credited ?? (0..<81).filter { r.journal.start[$0].value == 0 && values[$0] != 0 && !isWrong($0) })
        firstRun = r.firstRun
        unrevealed = r.unrevealed
        if let h = r.highlights, h.count == 81 { highlights = h }
        wasGuided = r.wasGuided ?? false
        guided = (r.guided ?? false) && canGuide
        refreshAutoComplete()
        if let d = drill, drillState == .searching {
            if spotlight != nil { drillTargets = d.targets(); prepareSpotlight(); prepareTutorial() } else { loadDrillTargets() }
        }
        startTracking()
        // The move being worked on keeps its start, its mistakes and the help it had.
        if let m = r.currentMove, var s = segment {
            s.start = m.start
            s.mistakes = m.mistakes
            s.hintLevel = [s.hintLevel, m.hintLevel.flatMap(HintLevel.init)].compactMap { $0 }.max()
            segment = s
        }
        refreshGuide()
    }

    var record: GameRecord {
        GameRecord(id: id, puzzle: puzzle, solution: solution, journal: journal, elapsed: elapsed(),
                   difficulty: difficulty, level: level, techniqueLevel: techniqueLevel, hardest: hardest,
                   techniques: techniques, dailyKey: dailyKey, practice: practice, completed: isComplete,
                   drill: drill, drillState: drill == nil ? nil : drillState, moves: moves, campaign: campaign,
                   spotlight: spotlight, firstRun: firstRun, unrevealed: unrevealed, imported: imported ? true : nil,
                   highlights: highlights.contains { $0 != 0 } ? highlights : nil,
                   guided: guided ? true : nil, wasGuided: wasGuided ? true : nil,
                   credited: credited.isEmpty ? nil : credited.sorted(),
                   currentMove: segment.map { .init(start: $0.start, mistakes: $0.mistakes, hintLevel: $0.hintLevel?.rawValue) })
    }

    var title: String {
        if let ch = campaign?.chapterInfo { return ch.title }
        if let drill { return "Drill: \(drill.technique.name)" }
        if let practice { return "Practice: \(practice.name)" }
        if imported { return "Imported" }
        return dailyKey != nil ? "Daily" : levelName
    }

    /// "Medium 3" for a rated puzzle, else the tier's name.
    var levelName: String { level?.name ?? difficulty.name }

    // MARK: Clock

    func elapsed(at date: Date = Date.now) -> Double {
        accumulated + (resumedAt.map { date.timeIntervalSince($0) } ?? 0)
    }
    func pauseClock() {
        accumulated = elapsed()
        resumedAt = nil
        resumesOnFocus = false
    }
    /// Starts the clock, or, while the window is out of focus, starts it once the window is back.
    func resumeClock() {
        guard resumedAt == nil, !isComplete, holds.isEmpty, !autoCompleting else { return }
        if isFocused { resumedAt = Date.now } else { resumesOnFocus = true }
    }
    var isPaused: Bool { resumedAt == nil }

    /// Something that hides the board, or part of it. The clock stands still while there's any, even when the app
    /// comes back to the front meanwhile.
    enum ClockHold { case left, otherTab, sheet, dealing }
    private var holds: Set<ClockHold> = []

    func hold(_ h: ClockHold) {
        holds.insert(h)
        pauseClock()
    }

    /// Starts the clock again if `h` was the last thing holding it.
    func release(_ h: ClockHold) {
        if holds.remove(h) != nil { resumeClock() }
    }

    /// The board is back on screen, whatever held the clock before.
    func returnToBoard() {
        holds = []
        resumeClock()
    }

    /// Whether the game's window is the one in front (macOS: key or main, with the app active).
    /// The clock runs only then: losing focus stops it, and getting it back restarts it if it
    /// was running (or `resumeClock` was called meanwhile). iOS leaves this true.
    private(set) var isFocused = true
    private var resumesOnFocus = false

    func setFocused(_ focused: Bool) {
        guard focused != isFocused else { return }
        if focused {
            isFocused = true
            if resumesOnFocus { resumeClock() }
            resumesOnFocus = false
        } else {
            let running = !isPaused
            pauseClock()
            isFocused = false
            resumesOnFocus = running
        }
    }

    // MARK: Queries

    func isGiven(_ c: Int) -> Bool { givens.contains(c) }
    func value(_ c: Int) -> Int { Int(values[c]) }
    func isWrong(_ c: Int) -> Bool { values[c] != 0 && Int(values[c]) != solution[c] }
    /// A wrong digit still waiting for the player's next move before it's shown (`unrevealed`).
    func isUnrevealed(_ c: Int) -> Bool { unrevealed.map { $0.cell == c && values[c] == UInt8($0.digit) } ?? false }

    /// Cells whose value repeats in one of their houses.
    var conflicts: Set<Int> { Self.conflicts(in: values) }

    /// The conflicts the player is shown: none for a digit still `unrevealed`, neither it nor the
    /// cells it repeats with, until the next move.
    var shownConflicts: Set<Int> {
        guard let u = unrevealed, values[u.cell] == UInt8(u.digit) else { return conflicts }
        var v = values
        v[u.cell] = 0
        return Self.conflicts(in: v)
    }

    static func conflicts(in values: [UInt8]) -> Set<Int> {
        var out = Set<Int>()
        for h in Geometry.houses {
            var seen: [Int: Int] = [:]
            for c in h where values[c] != 0 {
                if let other = seen[Int(values[c])] { out.insert(c); out.insert(other) } else { seen[Int(values[c])] = c }
            }
        }
        return out
    }

    /// How many copies of `d` are still to place (none with too many on the board).
    func remaining(_ d: Int) -> Int { max(0, 9 - values.reduce(0) { $0 + ($1 == UInt8(d) ? 1 : 0) }) }

    /// How many undos reach the last board with no wrong digit on it, or nil when the board is right.
    var undosToLastCorrect: Int? {
        guard (0..<81).contains(where: isWrong) else { return nil }
        return journal.undos { v in (0..<81).allSatisfy { v[$0] == 0 || Int(v[$0]) == self.solution[$0] } }
    }

    func noteKind(_ c: Int) -> NoteKind { journal.styles[c] }

    /// Whether the cell's notes are drawn centered right now. Auto notes go by the Note style
    /// setting as it is, not as it was when they went in: with Manual they're in the grid.
    func drawsCentered(_ c: Int, _ notation: NoteNotation = Prefs.noteNotation) -> Bool {
        switch noteKind(c) {
        case .grid: false
        case .center: true
        case .auto: notation == .auto && isLocked(c)
        }
    }

    /// Whether the cell's notes are all in a naked single, pair or triple: up to three
    /// empty cells of one house whose notes, together, are that many digits.
    func isLocked(_ c: Int) -> Bool {
        let mine = notes[c]
        guard values[c] == 0, mine != 0, mine.nonzeroBitCount <= 3 else { return false }
        // Every set of up to three digits that holds this cell's notes.
        var sets = [mine]
        for d in 1...9 where mine & Mask.bit(d) == 0 {
            sets += sets.filter { $0.nonzeroBitCount < 3 }.map { $0 | Mask.bit(d) }
        }
        return Geometry.housesOfCell[c].contains { h in
            let cells = Geometry.houses[h].filter { values[$0] == 0 && notes[$0] != 0 }
            return sets.contains { set in cells.count(where: { notes[$0] & ~set == 0 }) >= set.nonzeroBitCount }
        }
    }

    // MARK: Changing the board

    private var rules: BoardRules.Settings {
        if isOnboarding { return BoardRules.Settings() }
        return BoardRules.Settings(autoRemoveNotes: Prefs.autoRemoveNotes, protectValues: Prefs.protectValues,
                            reenterUndoes: Prefs.reenterUndoes, smartEntry: Prefs.smartEntry,
                            smartLogic: Prefs.smartEntryLogic, skipClashingNotes: Prefs.smartEntrySkipsClashes)
    }

    /// Works out what a command changes and records it. The one way the board changes, apart
    /// from undo, redo, a hint's Apply and auto-complete, which build their actions themselves.
    /// Returns whether anything happened.
    @discardableResult
    private func perform(_ command: Command) -> Bool {
        guard !autoCompleting else { return false }
        switch BoardRules.resolve(command, in: journal, settings: rules, justNoted: strayNotes) {
        case .nothing:
            return false
        case .refuse(let c):
            refuse(c)
            return false
        case .undo:
            undo()
            return true
        case let .apply(resolved, changes):
            commit(Action(source: .player, command: resolved, changes: changes))
            return true
        }
    }

    /// The notes just written, which taking back out again is a stray touch, not an elimination
    /// (`Journal.justNoted`), except those the planner's move asks to cross out.
    private var strayNotes: Set<Candidate> {
        guard let m = planner.current, m.kind == .removeNotes else { return journal.justNoted }
        return journal.justNoted.subtracting(m.items)
    }

    /// Appends an action and lets the game react to it.
    private func commit(_ a: Action) {
        hint = nil
        let applied = journal.append(a, at: elapsed())
        react(to: applied)
    }

    /// What follows from an action besides the cells it changed: mistakes, flashes, the
    /// drill and completion checks, move tracking.
    private func react(to a: Action) {
        switch a.source {
        case .player:
            if let p = a.placement {
                placed(p)
            } else if case .toggleNote = a.command, !a.changes.contains(where: { $0.cause == .declined }) {
                breakFirstRun()
            } else if case .setNote = a.command {
                breakFirstRun()
            } else if a.command.isFill && a.command != .unfill {
                breakFirstRun()
            }
        case .hint:
            for ch in a.changes where ch.cause == .direct && ch.after.value != 0 && ch.after.value != ch.before.value {
                flashIfCompleted(Int(ch.after.value))
            }
        case .autoComplete, .debug:
            break
        }
        trackProgress(tracked: a.source == .player || a.source == .hint, applied: a.source == .hint)
        checkDrill()
        checkComplete()
        refreshGuide()
    }

    /// The player put digit `p` on the board: count it if it's wrong, or hold it (`unrevealed`)
    /// when the mistake mode would mark it, and check the opening run and the digit.
    private func placed(_ p: Candidate) {
        let c = p.cell, d = p.digit
        if revealed?.cell == c { revealed = nil }
        if delaysMistakes && unrevealed == nil && wouldMark(c) {
            // On a full board there's no next move to wait for.
            if values.contains(0) { unrevealed = p } else { revealed = p }
        }
        countMarked()
        trackFirstRun(d, at: c)
        flashIfCompleted(d)
    }

    /// Counts the wrong digits marked red now that haven't been counted. A wrong digit the player isn't shown
    /// (one that breaks no rule yet with Rule conflicts, any with mistakes off) is no mistake until it is.
    private func countMarked() {
        let marked: [Int] = switch Prefs.mistakeMode {
        case .solution: Array(0..<81)
        case .conflicts: shownConflicts.sorted()
        case .off: []
        }
        for c in marked where isWrong(c) && !isUnrevealed(c) && !journal.isCounted(Candidate(c, value(c))) {
            countMistake(Candidate(c, value(c)))
        }
    }

    private func countMistake(_ m: Candidate) {
        journal.noteMistake(m, at: elapsed())
        segment?.mistakes += 1
    }

    /// After undo, redo or a rewind: the board jumped, which isn't a move of the player's.
    private func historyMoved() {
        hint = nil
        // Undoing the unrevealed digit is a correction: it's never counted.
        if let u = unrevealed, values[u.cell] != UInt8(u.digit) { unrevealed = nil }
        countMarked()
        trackProgress(tracked: false, applied: false)
        checkDrill()
        refreshAutoComplete()
        refreshGuide(rewound: true)
    }

    func undo() {
        let t = trace("undo"); defer { t.end() }
        guard !autoCompleting, !isComplete, journal.canUndo else { return }
        journal.undo(at: elapsed())
        historyMoved()
    }

    func redo() {
        let t = trace("redo"); defer { t.end() }
        guard !autoCompleting, !isComplete, journal.canRedo else { return }
        journal.redo(at: elapsed())
        historyMoved()
    }

    // MARK: Game menu

    /// Takes the board back to the start, notes and all, for good (no redo). The clock and the
    /// counts of mistakes and hints carry on: a restart isn't a new game.
    func restart() {
        let t = trace("restart"); defer { t.end() }
        guard !autoCompleting, !isComplete, journal.cursor > 0 else { return }
        journal.rewind(journal.cursor, at: elapsed())
        highlights = Array(repeating: 0, count: 81)
        historyMoved()
    }

    var hasHighlights: Bool { highlights.contains { $0 != 0 } }

    func clearHighlights() {
        let t = trace("clearHighlights"); defer { t.end() }
        highlights = Array(repeating: 0, count: 81)
    }

    /// Drills and lessons ask about one position as it was found, so only games can be shuffled.
    var canShuffle: Bool { drill == nil && !isComplete }

    /// Shows the same game turned, mirrored or relabeled (`GridTransform`): the puzzle, its
    /// solution, every move so far (`Journal.transformed`) and the player's highlights move with
    /// it, so nothing is lost, undo included. A fresh look for a player who's stuck.
    func shuffle(_ tr: GridTransform) {
        let t = trace("shuffle", ["digitMap": tr.digitMap.map(Int.init), "rowOrder": tr.rowOrder, "colOrder": tr.colOrder,
                                  "transpose": tr.transpose]); defer { t.end() }
        guard canShuffle, !autoCompleting else { return }
        hint = nil
        lastHint = nil
        coach = nil
        highlighting = nil
        puzzle = tr.apply(puzzle)
        solution = tr.apply(solution)
        givens = CellSet(givens.map(tr.cell))
        journal = journal.transformed(by: tr)
        highlights = tr.cells(highlights)
        credited = Set(credited.map(tr.cell))
        for i in moves.indices { moves[i].cell = moves[i].cell.map(tr.cell) }
        shuffles.append(tr)
        unrevealed = unrevealed.map(tr.candidate)
        if var run = firstRun, run.digit != 0 { run.digit = tr.digit(run.digit); firstRun = run }
        if var s = segment { s.values = tr.cells(s.values.map(tr.digit)); segment = s }
        let sel = selected.map(tr.cell)
        selected = sel
        lastCell = lastCell.map(tr.cell)
        lastDigit = lastDigit.map(tr.digit)
        if let a = armed { armed = ArmedDigit(digit: tr.digit(a.digit), mode: a.mode) }
        refreshAutoComplete()
        // The move in progress is in the old digits and cells: start afresh.
        planner = GuidedSolve()
        guideHistory = [:]
        refreshGuide()
    }

    // MARK: Input

    /// Tapping a cell applies the armed digit, or toggles selection.
    /// `asNote`: shift-click, which enters the armed digit as a note whichever pad it was armed from.
    func tapCell(_ c: Int, asNote: Bool = false) {
        let t = trace("tapCell", ["cell": c, "asNote": asNote]); defer { t.end() }
        guard !autoCompleting, inSpotlight(c) else { return }
        if let b = highlighting {
            highlights[c] = highlights[c] == b.value ? 0 : b.value
            return
        }
        if let a = armed {
            enter(a.digit, a.mode, at: c, asNote: asNote)
            return
        }
        // Tapping a cell of a multi-selection selects just that cell.
        selected = selected == c && multiSelection.isEmpty ? nil : c
        lastCell = c
        lastDigit = nil
    }

    /// A digit entered in one cell in `mode`: a note toggle or a placement. On the smart pad, which
    /// has no Digits mode, the digit already in the cell takes it back out (`BoardRules.decline`),
    /// and another digit there is refused, as typo protection would.
    private func enter(_ d: Int, _ mode: EntryMode, at c: Int, asNote: Bool = false) {
        if let k = mode.noteKind, usesSmartPad, values[c] != 0 {
            if values[c] == UInt8(d) { toggleNote(d, at: c, kind: k) } else if !isGiven(c) && !isComplete { refuse(c) }
        } else if let k = mode.noteKind {
            toggleNote(d, at: c, kind: k)
        } else if asNote {
            toggleNote(d, at: c, kind: newNoteKind)
        } else {
            place(d, at: c)
        }
    }

    /// Tapping a pad digit (or typing it): with a selected cell, enter it there;
    /// otherwise arm the digit so it can be applied to many cells. Tapping the armed digit disarms it.
    /// `mode`: what the key enters (`EntryInterpreter.mode(for:in:)`).
    func tapDigit(_ d: Int, mode: EntryMode) {
        let t = trace("tapDigit", ["digit": d, "small": mode.isNote, "kind": (mode.noteKind ?? .grid).rawValue]); defer { t.end() }
        guard !autoCompleting else { return }
        highlighting = nil
        if !multiSelection.isEmpty {
            applyToSelection(d, kind: mode.noteKind ?? newNoteKind)
            return
        }
        if let c = selected {
            enter(d, mode, at: c)
            if !mode.isNote {
                // A value finishes with that cell: clear the selection so the next digit tap arms a digit.
                // A move the spotlight bounced leaves the cell selected for another try.
                if values[c] != 0 || !spotlightActive { selected = nil }
                lastDigit = values[c] != 0 ? d : nil
            }
            return
        }
        lastDigit = nil
        let a = ArmedDigit(digit: d, mode: mode)
        armed = armed == a ? nil : a
    }

    /// A digit from a pad key or the keyboard, its mode decided by `EntryInterpreter`.
    func tapDigit(_ d: Int, from source: KeySource) {
        tapDigit(d, mode: EntryInterpreter.mode(for: source, in: entryContext))
    }

    /// The older two-field form, for logs and tests: a small digit enters notes of `kind`.
    func tapDigit(_ d: Int, small: Bool, kind: NoteKind = .grid) {
        tapDigit(d, mode: small ? .note(kind) : .value)
    }

    func clearSelection() {
        let t = trace("clearSelection"); defer { t.end() }
        selected = nil
        armed = nil
        lastDigit = nil
    }

    func place(_ d: Int, at c: Int) {
        let t = trace("place", ["digit": d, "cell": c]); defer { t.end() }
        guard !isComplete, !isGiven(c), inSpotlight(c) else { return }
        if spotlightActive && values[c] != UInt8(d) && !answersSpotlight(d, at: c) { bounce(d, at: c); return }
        // Typo protection: a value never replaces another; the player clears the cell first.
        if values[c] != 0 && values[c] != UInt8(d) && Prefs.protectValues { refuse(c); return }
        guard mayMove(touching: [c]) else { return }
        perform(.place(digit: d, cell: c))
    }

    /// Adding a note also sets how the cell draws its notes. `confirms`: with Smart Entry, a press
    /// on a digit the board and the player's eliminations prove enters it instead, and one on
    /// that digit in its own cell takes it back out (`BoardRules`). Old move logs' right-clicks,
    /// which only ever removed, pass false.
    func toggleNote(_ d: Int, at c: Int, kind: NoteKind = .grid, confirms: Bool = true) {
        let t = trace("toggleNote", ["digit": d, "cell": c, "kind": kind.rawValue, "confirms": confirms]); defer { t.end() }
        let declines = confirms && usesSmartPad && values[c] == UInt8(d) && !isGiven(c)
        guard !isComplete, values[c] == 0 || declines, inSpotlight(c), mayMove(touching: [c]) else { return }
        // Smart Entry would enter it: in a spotlight question, only the answer goes in, as in `place`.
        if spotlightActive, confirms, rules.smartEntry, values[c] == 0, !answersSpotlight(d, at: c),
           BoardRules.proves(d, at: c, in: journal, logic: rules.smartLogic) { bounce(d, at: c); return }
        perform(.toggleNote(digit: d, cell: c, kind: kind, confirms: confirms))
    }

    /// Tap and hold on the smart pad: enter `d` in `c` as a digit, whatever Smart Entry would make
    /// of the press (a digit it can't prove, or no note there). It's a placement like a typed one,
    /// so a wrong digit counts as a mistake. Holding a cell's own digit leaves it alone. Returns
    /// whether the hold was the smart pad's, so the press doesn't also act as a tap.
    @discardableResult
    func holdDigit(_ d: Int, at c: Int) -> Bool {
        let t = trace("holdDigit", ["digit": d, "cell": c]); defer { t.end() }
        guard usesSmartPad, !autoCompleting else { return false }
        if values[c] != UInt8(d) && !isGiven(c) { place(d, at: c) }
        return true
    }

    /// Holding a smart pad key: with a cell selected, its digit goes in there (`holdDigit`).
    /// Returns whether it did anything, so the key's own tap is skipped.
    @discardableResult
    func holdKey(_ d: Int) -> Bool {
        let t = trace("holdKey", ["digit": d]); defer { t.end() }
        guard usesSmartPad, multiSelection.isEmpty, let c = selected else { return false }
        holdDigit(d, at: c)
        if values[c] != 0 { selected = nil }
        return true
    }

    func erase() {
        let t = trace("erase"); defer { t.end() }
        guard !isComplete, !autoCompleting else { return }
        let cells = selectedCells.filter { !isGiven($0) && (values[$0] != 0 || notes[$0] != 0) }
        guard !cells.isEmpty, mayMove(touching: cells) else { return }
        perform(.clear(cells: cells))
    }

    /// The Fill key: fills every empty cell with all candidates that don't conflict with placed
    /// values. Pressed again, it takes back the notes it added that the player hasn't touched
    /// since. Pressed a third time, it puts back exactly what it took, less what a placed digit
    /// now rules out (`BoardRules`, `Journal.fillOwned` / `refillable`).
    func fillNotes() {
        let t = trace("fillNotes"); defer { t.end() }
        guard !isComplete, mayMove() else { return }
        perform(.fill(kind: newNoteKind))
    }

    /// Long-press on Fill: fills every candidate, even when Fill would take its notes back.
    func fillAllNotes() {
        let t = trace("fillAllNotes"); defer { t.end() }
        guard !isComplete, mayMove() else { return }
        perform(.fillAll(kind: newNoteKind))
    }

    /// Long-press on Fill: removes every note on the board, the player's included. One undo step.
    func clearAllNotes() {
        let t = trace("clearAllNotes"); defer { t.end() }
        guard !isComplete, notes.contains(where: { $0 != 0 }), mayMove() else { return }
        perform(.clearAllNotes)
    }

    // MARK: Typo protection and delayed mistakes

    /// Mistakes wait a move whenever the player is told about them, whichever way (`wouldMark`),
    /// and never in a spotlight question, which bounces wrong digits itself.
    private var delaysMistakes: Bool { !isOnboarding && Prefs.delayMistakes && Prefs.mistakeMode != .off && !spotlightActive }

    /// Whether the chosen mistake mode marks the digit in `c`: a wrong one when checking against
    /// the solution, one that repeats in its row, column or box with Rule conflicts.
    private func wouldMark(_ c: Int) -> Bool {
        switch Prefs.mistakeMode {
        case .solution: isWrong(c)
        case .conflicts: conflicts.contains(c)
        case .off: false
        }
    }

    /// Called before every move. With a digit still unrevealed, the move doesn't happen: the digit
    /// is shown instead (and counted if it's wrong, `countMarked`), and the player sees it before going on. A
    /// move that changes that cell (`touching`) is a correction, and goes ahead with nothing counted.
    /// While Finish fills the board, no move goes ahead.
    private func mayMove(touching cells: [Int] = []) -> Bool {
        guard !autoCompleting else { return false }
        guard let u = unrevealed else { return true }
        unrevealed = nil
        guard values[u.cell] == UInt8(u.digit), !cells.contains(u.cell) else { return true }
        countMarked()
        // Held under a setting since turned off: it doesn't stop the move.
        guard delaysMistakes else { return true }
        revealed = u
        return false
    }

    /// A value typed over another: nothing changes; the cell flashes to show what's there.
    private func refuse(_ c: Int) {
        flashes[c] += 1
        refusals += 1
    }

    /// The first digit the player places starts a run; it's done once every copy of that digit is on
    /// the board, and broken by any other digit, a wrong copy, a note or a hint before then.
    private func trackFirstRun(_ d: Int, at c: Int) {
        var run = firstRun ?? FirstDigitRun(digit: d)
        guard !run.broken, !run.done else { return }
        if d != run.digit || d != solution[c] {
            run.broken = true
        } else if (0..<81).allSatisfy({ solution[$0] != d || values[$0] == UInt8(d) }) {
            run.done = true
        }
        firstRun = run
    }

    /// A note or a hint before the opening run is done ends it.
    private func breakFirstRun() {
        guard firstRun?.done != true else { return }
        firstRun = FirstDigitRun(digit: firstRun?.digit ?? 0, broken: true)
    }

    // MARK: Drags and multi-selection

    /// One note applied to many cells, by a drag with a digit armed or to a multi-selection. It
    /// either adds or removes everywhere (decided up front), and it is one undo step: the first
    /// cell it changes appends an action, each later one adds to it.
    private struct Edit {
        var digit: Int
        var kind: NoteKind
        var adding: Bool
        var cells: [Int] = []
        /// The notes the move before the edit added (`strayNotes`), kept for its later cells,
        /// which amend the edit's own action: a drag back over a drag's notes takes them all back.
        var justNoted: Set<Candidate> = []
        /// An unrevealed mistake stopped it (`mayMove`); it changes nothing more.
        var stopped = false
    }

    /// A drag in progress: applying the armed digit as a note (`edit`), or, with nothing armed, selecting.
    /// Nothing happens until it leaves its first cell (`start`); until then `visited` is empty.
    private struct Stroke {
        var start: Int
        var onePad: Bool
        var edit: Edit?
        var visited = CellSet()
        /// A highlighter drag: the value every cell it crosses gets.
        var paint: UInt8?
    }
    private var stroke: Stroke?
    /// A drag is under the finger; the board's glass keeps up with it (`GlassHighlights`).
    var isStroking: Bool { stroke != nil }

    /// Starts a drag at cell `c`. A drag only ever enters notes: with a big digit armed, it first
    /// switches the pads to notes (`switchToNotes`). The first cell decides whether the drag adds
    /// or removes the note, and every cell it crosses gets the same change. With nothing armed it
    /// selects the cells it crosses. A drag that never leaves its first cell was a tap that
    /// wobbled (a click with a moving mouse, a finger rolling), so it does nothing until it leaves,
    /// and ending there acts as a tap (`endStroke`), "Smart Entry" included.
    func beginStroke(at c: Int, onePad: Bool) {
        let t = trace("beginStroke", ["cell": c, "onePad": onePad]); defer { t.end() }
        guard !autoCompleting, !isComplete, inSpotlight(c) else { return }
        stroke = Stroke(start: c, onePad: onePad)
        // A highlighter drag paints (or, starting on a cell already this color, clears) every cell it crosses.
        if let b = highlighting { stroke?.paint = highlights[c] == b.value ? 0 : b.value }
    }

    /// The drag has left its first cell: it's a drag. Select the first cell, or apply the armed
    /// digit's note to it.
    private func commit(_ s: inout Stroke) {
        let c = s.start
        s.visited.insert(c)
        guard armed != nil else {
            selected = c
            lastCell = c
            lastDigit = nil
            return
        }
        switchToNotes(onePad: s.onePad)
        guard let a = armed else { return }
        let adding = values[c] != 0 || notes[c] & Mask.bit(a.digit) == 0
        s.edit = Edit(digit: a.digit, kind: a.kind, adding: adding)
        apply(&s.edit!, to: c)
    }

    /// Switches entry from values to notes, if it isn't already: with one pad, to the last note mode
    /// (the armed digit follows it); with two, the armed digit moves to the notes pad.
    private func switchToNotes(onePad: Bool) {
        if usesSmartPad { return }
        if onePad {
            if padMode == .digits { padMode = lastNoteMode; entryModeSwitches += 1 }
        } else if let a = armed, !a.small {
            armed = ArmedDigit(digit: a.digit, mode: EntryInterpreter.notes(in: entryContext))
            entryModeSwitches += 1
        }
    }

    /// Applies the drag to `c`, once per cell per drag.
    func extendStroke(to c: Int) {
        let t = trace("extendStroke", ["cell": c]); defer { t.end() }
        guard var s = stroke, !isComplete, !s.visited.contains(c) else { return }
        if let v = s.paint {
            if s.visited.isEmpty {
                guard c != s.start else { return }
                s.visited.insert(s.start)
                highlights[s.start] = v
            }
            s.visited.insert(c)
            highlights[c] = v
            stroke = s
            return
        }
        // Drag to add notes off: the drag stays a tap on its first cell (`endStroke`).
        guard Prefs.dragNotes else { return }
        if s.visited.isEmpty {
            guard c != s.start else { return }
            commit(&s)
        }
        s.visited.insert(c)
        defer { stroke = s }
        if s.edit != nil {
            apply(&s.edit!, to: c)
        } else if !inSpotlight(c) {
            return
        } else if s.visited.count > 1 {
            // Leaving the first cell turns the selection into a multi-selection, which takes notes only.
            multiSelection = s.visited
            if s.visited.count == 2 { switchToNotes(onePad: s.onePad) }
        }
    }

    func endStroke() {
        let t = trace("endStroke"); defer { t.end() }
        guard let s = stroke else { return }
        stroke = nil
        if s.visited.isEmpty { tapCell(s.start) } else { refreshGuide() }
    }

    /// A pad digit with several cells selected, always as a note (a big digit too: a value goes in
    /// one cell at a time). It is added to every empty selected cell unless all of them have it, in
    /// which case it is removed from all.
    private func applyToSelection(_ d: Int, kind: NoteKind) {
        guard !isComplete else { return }
        let cells = multiSelection.array
        let bit = Mask.bit(d)
        let adding = cells.contains { values[$0] == 0 && notes[$0] & bit == 0 && !BoardRules.skipsNote(d, at: $0, in: journal, settings: rules) }
        var e = Edit(digit: d, kind: kind, adding: adding)
        for c in cells { apply(&e, to: c) }
    }

    private func apply(_ e: inout Edit, to c: Int) {
        let bit = Mask.bit(e.digit)
        let changes = values[c] == 0 && (notes[c] & bit != 0) != e.adding
            && !(e.adding && BoardRules.skipsNote(e.digit, at: c, in: journal, settings: rules))
        guard changes, !e.stopped, !isComplete, !autoCompleting, inSpotlight(c) else { return }
        e.cells.append(c)
        let command = Command.setNote(digit: e.digit, cells: e.cells, adding: e.adding, kind: e.kind)
        if e.cells.count == 1 {
            // Only before the edit's first change: a wrong digit it placed itself doesn't stop it.
            guard mayMove(touching: [c]) else { e.stopped = true; e.cells = []; return }
            e.justNoted = strayNotes
            perform(command)
            return
        }
        guard case let .apply(_, cellChanges) = BoardRules.resolve(.setNote(digit: e.digit, cells: [c], adding: e.adding, kind: e.kind),
                                                                   in: journal, settings: rules, justNoted: e.justNoted) else { return }
        if journal.amend(with: cellChanges, command: command) {
            checkDrill()
        } else {
            perform(command)
        }
    }

    /// Long-press on a cell: switch between entering values and notes. With one pad, Digits and the
    /// last note mode (Notes or Center) trade places; with two, the armed digit moves to the other pad
    /// (with nothing armed there's no mode to switch).
    func switchEntryMode(onePad: Bool) {
        let t = trace("switchEntryMode", ["onePad": onePad]); defer { t.end() }
        // The smart pad only enters notes: there's no mode to switch.
        guard !autoCompleting, !isComplete, !usesSmartPad, highlighting == nil else { return }
        if onePad {
            padMode = padMode == .digits ? lastNoteMode : .digits
        } else if let a = armed {
            armed = ArmedDigit(digit: a.digit, mode: a.small ? .value : EntryInterpreter.notes(in: entryContext))
        } else {
            return
        }
        entryModeSwitches += 1
    }

    /// Picking a mode on the one-pad switch. Notes or Center with selected cells that have notes also
    /// redraws their notes that way, so the button toggles the cells' style (undoably).
    func choosePadMode(_ m: PadMode) {
        let t = trace("choosePadMode", ["mode": "\(m)"]); defer { t.end() }
        padMode = m
        guard m != .digits, !isComplete else { return }
        let kind = m.noteKind(Prefs.noteNotation)
        let cells = selectedCells.filter { values[$0] == 0 && notes[$0] != 0 && noteKind($0) != kind }
        guard !cells.isEmpty else { return }
        perform(.restyle(cells: cells, kind: kind))
    }

    enum MoveKind { case cell, box, edge }

    /// Moves the selection one cell, one box (same position in the neighboring box), or to the edge.
    /// Cell and box moves wrap around the board.
    func moveSelection(dr: Int, dc: Int, kind: MoveKind = .cell) {
        let t = trace("moveSelection", ["dr": dr, "dc": dc, "kind": "\(kind)"]); defer { t.end() }
        let c = selected ?? lastCell ?? 40
        var r = c / 9, col = c % 9
        switch kind {
        case .cell:
            r = (r + dr + 9) % 9; col = (col + dc + 9) % 9
        case .box:
            r = (r + 3 * dr + 9) % 9; col = (col + 3 * dc + 9) % 9
        case .edge:
            if dr != 0 { r = dr < 0 ? 0 : 8 }
            if dc != 0 { col = dc < 0 ? 0 : 8 }
        }
        selected = r * 9 + col
        lastCell = selected
        lastDigit = nil
    }

    /// Flashes `d` when all nine are on the board with no row, column, or box repeated.
    /// Judged from what the player sees, not the solution, so it never gives away a mistake.
    private func flashIfCompleted(_ d: Int) {
        let cells = (0..<81).filter { values[$0] == UInt8(d) }
        guard cells.count == 9,
              Set(cells.map { $0 / 9 }).count == 9,
              Set(cells.map { $0 % 9 }).count == 9,
              Set(cells.map { $0 / 27 * 3 + $0 % 9 / 3 }).count == 9 else { return }
        for c in cells { flashes[c] += 1 }
        digitsCompleted += 1
    }

    private func checkComplete() {
        refreshAutoComplete()
        if !isComplete && values == solution.cells {
            isComplete = true
            pauseClock()
            selected = nil
            armed = nil
            hint = nil
        }
    }

    // MARK: Auto-complete

    static let singlesSolver = HumanSolver(allowing: [.fullHouse, .hiddenSingleBox, .hiddenSingleLine, .nakedSingle])

    /// Offered above Beginner when there are no wrong entries, few cells remain, and
    /// singles alone finish the puzzle from here.
    func refreshAutoComplete() {
        canAutoComplete = remainingPlacements() != nil
    }

    /// The remaining placements in the order a singles-only solve finds them, or nil if not eligible.
    private func remainingPlacements() -> [Candidate]? {
        guard difficulty > .beginner, Prefs.autoComplete, !isComplete, !autoCompleting else { return nil }
        let empty = values.reduce(0) { $0 + ($1 == 0 ? 1 : 0) }
        guard empty > 0, empty <= Prefs.autoCompleteThreshold else { return nil }
        guard !(0..<81).contains(where: { isWrong($0) }) else { return nil }
        let log = Self.singlesSolver.solve(Board(Grid(cells: values)))
        guard log.solved, log.final.values == solution.cells else { return nil }
        return log.steps.flatMap(\.placements)
    }

    /// What each auto-completed digit adds to the (paused) clock.
    static let autoCompleteSecondsPerDigit = 0.5

    /// Fills the rest of the board, one cell at a time unless `animated` is false. One undo step.
    /// The clock stays paused, and each digit adds `autoCompleteSecondsPerDigit` to it.
    func autoComplete(animated: Bool) async {
        let t = trace("autoComplete", ["animated": animated]); defer { t.end() }
        guard let placements = remainingPlacements() else { return }
        pauseClock()
        autoCompleting = true
        canAutoComplete = false
        selected = nil
        armed = nil
        lastDigit = nil
        hint = nil
        toFill = placements
        filledAny = false
        while !toFill.isEmpty {
            fillNext()
            // Slow enough to watch each cell fill in.
            if animated { try? await Task.sleep(for: .milliseconds(500)) }
        }
        endAutoComplete()
    }

    /// The player left while Finish was filling the board: fills the rest at once.
    func finishNow() {
        guard autoCompleting else { return }
        while !toFill.isEmpty { fillNext() }
        endAutoComplete()
    }

    private func fillNext() {
        let p = toFill.removeFirst()
        // A placement like the player's: it takes its peers' copies of the digit with it.
        var e = BoardEdit(journal, autoRemoveNotes: Prefs.autoRemoveNotes)
        e.place(p.digit, at: p.cell)
        accumulated += Self.autoCompleteSecondsPerDigit
        if !filledAny || !journal.amend(with: e.changes) {
            journal.append(Action(source: .autoComplete, command: .autoComplete, changes: e.changes), at: elapsed())
        }
        filledAny = true
        // Flash just this cell rather than highlighting every cell with the digit.
        flashes[p.cell] += 1
        flashIfCompleted(p.digit)
    }

    private func endAutoComplete() {
        // `finishNow` may have ended it while `autoComplete` slept.
        guard autoCompleting else { return }
        autoCompleting = false
        trackProgress(tracked: false, applied: false)
        checkComplete()
        refreshGuide()
    }

    #if DEBUG
    /// Test hook: fill every empty cell from the solution except the last `leaving` ones.
    /// With `ones`, the cells left are ones whose answer is 1 where possible, so a UI test that
    /// tries digits in order solves at once.
    func debugPrefill(leaving: Int, wrong: Bool, ones: Bool = false) {
        var empties = (0..<81).filter { values[$0] == 0 }
        if ones { empties = empties.filter { solution[$0] != 1 } + empties.filter { solution[$0] == 1 } }
        var e = BoardEdit(journal, autoRemoveNotes: false)
        for c in empties.dropLast(leaving) { e.setValue(UInt8(solution[c]), at: c) }
        if wrong, let c = empties.first { e.setValue(UInt8(solution[c] % 9 + 1), at: c) }
        guard !e.changes.isEmpty else { return }
        let a = journal.append(Action(source: .debug, command: .debug, changes: e.changes), at: elapsed())
        react(to: a)
    }

    /// Follows the guide `moves` gestures in, as a player's taps, holds and drags would (`-guided n`).
    func debugFollowGuide(_ moves: Int, until technique: String? = nil) async {
        for _ in 0..<moves {
            await planned()
            guard let m = guidedMove, let g = guidedGestures.first else { return }
            if let technique, m.technique?.rawValue == technique { return }
            if g.count == 1 {
                if guidedHold { holdDigit(m.digit, at: g[0]) } else { tapCell(g[0]) }
                continue
            }
            beginStroke(at: g[0], onePad: Prefs.padLayout == .onePad)
            for (a, b) in zip(g, g.dropFirst()) {
                for c in GuidedSolve.crossed(a, b).sorted(by: { GuidedSolve.distance(a, $0) < GuidedSolve.distance(a, $1) }) {
                    extendStroke(to: c)
                }
            }
            endStroke()
        }
    }

    /// Every digit noted in every empty cell, clashes and all (`-allNotes`, for looking at the
    /// notes drawn as mistakes).
    func debugNoteEverything() {
        var e = BoardEdit(journal, autoRemoveNotes: false)
        for c in 0..<81 where values[c] == 0 { e.setNotes(Mask.all, at: c) }
        guard !e.changes.isEmpty else { return }
        let a = journal.append(Action(source: .debug, command: .debug, changes: e.changes), at: elapsed())
        react(to: a)
    }
    #endif

    // MARK: Drills

    private func loadDrillTargets() {
        guard let drill else { return }
        Task {
            drillTargets = await Task.detached(priority: .userInitiated) { drill.targets() }.value
            prepareTutorial()
            checkDrill()
        }
    }

    /// The target the player has carried out: its placements made and its eliminations gone from
    /// the notes, with the cell's answer still there (noted or placed), so clearing a cell's notes isn't it.
    var drillFoundStep: Step? {
        drillTargets.first { s in
            (spotlight?.accepts(s) ?? true)
                && s.placements.allSatisfy { values[$0.cell] == UInt8($0.digit) }
                && s.eliminations.allSatisfy { e in
                    let answer = solution[e.cell]
                    return values[e.cell] == 0 ? notes[e.cell] & Mask.bit(e.digit) == 0 && notes[e.cell] & Mask.bit(answer) != 0
                        : value(e.cell) == answer
                }
        }
    }

    private func checkDrill() {
        guard drill != nil, drillState == .searching, drillFoundStep != nil else { return }
        drillState = .found
        coach = nil
        guide = nil
        closeSegment(applied: false)
    }

    // MARK: Spotlight

    /// A campaign tutorial puzzle.
    var isTutorial: Bool {
        if case .tutorial = campaign?.step { return true }
        return false
    }

    /// The coaching card can show: during a spotlight question or a tutorial puzzle, until its
    /// move is found.
    var coaching: Bool { spotlightActive || (isTutorial && drill != nil && drillState == .searching) }

    /// The spotlight still limits moves: until its question is answered.
    var spotlightActive: Bool { spotlight != nil && drill != nil && drillState == .searching }

    /// Whether the player may act on a cell (always, unless a spotlight or the introduction's step leaves it out).
    func inSpotlight(_ c: Int) -> Bool {
        if let focus { return focus.cells.contains(c) }
        return !spotlightActive || spotlight!.cells.contains(c)
    }

    /// The answers to the spotlight's question.
    var spotlightTargets: [Step] { spotlight.map { sp in drillTargets.filter(sp.accepts) } ?? [] }

    /// Arms the named digit or selects the named cell, and shows the intro for an exact question.
    private func prepareSpotlight() {
        guard let sp = spotlight, drillState == .searching else { return }
        if let c = sp.cell { selected = c }
        if let d = sp.digit, sp.cell == nil { armed = ArmedDigit(digit: d, mode: .value) }
        if let intro = sp.intro { coach = .intro(intro) }
    }

    /// A tutorial puzzle's help (`TutorialStage`): before the player's own, its pattern's digit
    /// picked out on the pad (`Step.patternDigit`), armed as a value when the move places it and
    /// as a note otherwise; on the guided one, the move drawn on the board and explained.
    private func prepareTutorial() {
        guard let stage = campaign?.stage, stage != .alone, isTutorial, drillState == .searching, let d = drill,
              let target = spotlight == nil ? drillTargets.first : spotlightTargets.first else { return }
        if stage == .guided { guide = target }
        // A question names its own digit or cell (`prepareSpotlight`).
        guard spotlight == nil else { return }
        if stage == .guided { coach = .intro(target.explanation) }
        guard armed == nil, selected == nil, let digit = target.patternDigit(in: d.board) else { return }
        if target.placements.contains(where: { $0.digit == digit }) {
            armed = ArmedDigit(digit: digit, mode: .value)
        } else {
            if Prefs.padLayout == .onePad && padMode == .digits { padMode = lastNoteMode }
            armed = ArmedDigit(digit: digit, mode: EntryInterpreter.mode(for: Prefs.padLayout == .onePad ? .mainPad : .notesPad, in: entryContext))
        }
    }

    private func answersSpotlight(_ d: Int, at c: Int) -> Bool {
        spotlightTargets.contains { $0.placements.contains(Candidate(c, d)) }
    }

    /// A move inside the spotlight that isn't the answer: say why and leave the board as it was. A
    /// wrong digit is a mistake; a right digit that wasn't asked for isn't.
    private func bounce(_ d: Int, at c: Int) {
        guard let sp = spotlight else { return }
        let board = Board(Grid(cells: values))
        let feedback = SpotlightFeedback.judge(digit: d, at: c, board: board, solution: solution, asked: sp.technique)
        if d != solution[c] { countMistake(Candidate(c, d)) }
        coach = .feedback(feedback, cell: c)
        attempts += 1
    }

    // MARK: Guided solve

    /// Guided mode can be on in any game but a drill or lesson, until the puzzle is solved.
    var canGuide: Bool { drill == nil && !isComplete }

    /// Turns guided mode on or off (the game menu). On, the guide starts from the board as it is.
    func setGuided(_ on: Bool) {
        let t = trace("setGuided", ["on": on]); defer { t.end() }
        guard on != guided, !on || canGuide, !autoCompleting else { return }
        guided = on
        if on {
            wasGuided = true
            hint = nil
            coach = nil
            highlighting = nil
            selected = nil
            guideCardHidden = false
            planner = GuidedSolve()
            guideHistory = [:]
            // The move being worked on is now shown its answer.
            if var s = segment { s.hintLevel = .answer; segment = s }
            refreshGuide()
        } else {
            stopPlanning()
            showGuide(nil)
            armed = nil
        }
        Metrics.guided(self, on: on)
    }

    /// After the board changes: the guide's next move, its gestures with the player's settings,
    /// and its digit armed the way the pad would arm it. `rewound`: undo, redo or a restart moved
    /// the board through its history, so the guide goes back to where it was at that step (or
    /// starts afresh from a step it never saw).
    private func refreshGuide(rewound: Bool = false) {
        stopPlanning()
        guard guided else { return }
        if rewound {
            planner = guideHistory[journal.cursor] ?? GuidedSolve()
        } else {
            guideHistory[journal.cursor] = planner
        }
        guard !isComplete else { return showGuide(nil) }
        plan { [weak self] move in
            guard let self else { return }
            // The card slides in; after that only its words change.
            if guideCardMove == nil { withAnimation { self.showGuide(move) } } else { showGuide(move) }
        }
        // The last move is done, so the board stops pointing at it.
        if isPlanning { guidedMove = nil }
    }

    /// Shows the guide's move, or nothing when there is none.
    private func showGuide(_ move: GuideMove?) {
        let old = guideCardMove
        guidedMove = move
        guideCardMove = move
        guard let m = move else {
            guidedGestures = []
            guidedHold = false
            return
        }
        // A move part done keeps its drawing, and its gestures less the cells done, until its next digit.
        let continues = old.map(m.continues) ?? false
        if !continues { guidedMoveCount += 1 }
        guidedGestures = continues && old?.digit == m.digit
            ? GuidedSolve.trim(guidedGestures, to: m.cells)
            : GuidedSolve.gestures(m, values: values, notes: notes, skipsClashes: rules.skipClashingNotes, drags: Prefs.dragNotes)
        guidedHold = m.kind == .place && usesSmartPad
            && !SmartEntry.isProven(m.digit, at: m.cells[0], values: values, notes: notes, ruledOut: journal.ruledOut,
                                    declined: journal.declined, logic: rules.smartLogic)
        armGuide(m)
    }

    /// Hands the planner's next move on the board as it is to `show`: at once, unless it takes one of the hardest
    /// puzzles' searches. That one runs in the background (`isPlanning`), and a change to the board drops it.
    private func plan(near: Int? = nil, then show: @escaping @MainActor (GuideMove?) -> Void) {
        stopPlanning()
        var next = planner
        switch next.plan(journal, givens: givens, solution: solution, solver: guideSolver, level: techniqueLevel ?? .beginner1, near: near) {
        case .move(let m):
            planner = next
            show(m)
        case .search(let search) where !searchesAreSlow:
            planner = next
            show(planner.take(search.run()))
        case .search(let search):
            isPlanning = true
            let values = values, notes = notes
            let work = Task.detached(priority: .userInitiated) { search.run() }
            planning = Task { [weak self] in
                let found = await withTaskCancellationHandler { await work.value } onCancel: { work.cancel() }
                guard let self, !Task.isCancelled else { return }
                let t = trace("planFound"); defer { t.end() }
                stopPlanning()
                guard self.values == values, self.notes == notes else { return }
                show(planner.take(found))
            }
        }
    }

    private func stopPlanning() {
        planning?.cancel()
        planning = nil
        if isPlanning { isPlanning = false }
    }

    /// Waits for the move being worked out, if one is (tests, replays and launch arguments).
    func planned() async { await planning?.value }

    /// A search for the next move can take longer than a frame: from Master 2 up, or a campaign chapter that far along.
    /// Below that it's done on the spot, so the move shows in step with the change that led to it.
    private var searchesAreSlow: Bool {
        (techniqueLevel ?? campaign?.allowed.map(\.level).max() ?? .beginner1) >= .master2
    }

    /// Arms the move's digit as its pad key would: a digit for a placement (or for taking a wrong one
    /// out: entering it again clears it), a note otherwise. Picking the digit (and the one pad's
    /// mode) is the one thing the guide does for the player.
    private func armGuide(_ m: GuideMove) {
        let value = m.kind == .place || m.kind == .clear
        selected = nil
        lastDigit = nil
        if Prefs.padLayout == .onePad && !usesSmartPad {
            if value && padMode != .digits { padMode = .digits }
            if !value && padMode == .digits { padMode = lastNoteMode }
        }
        let source: KeySource = value || Prefs.padLayout == .onePad ? .mainPad : .notesPad
        let a = ArmedDigit(digit: m.digit, mode: EntryInterpreter.mode(for: source, in: entryContext))
        if armed != a { armed = a }
    }

    // MARK: Hints

    /// First press computes a hint at the nudge level; later presses reveal more.
    func requestHint() {
        let t = trace("requestHint"); defer { t.end() }
        // The guide is already showing the answer.
        guard !isComplete, !guided, !isPlanning else { return }
        if var h = hint {
            if var next = HintLevel(rawValue: h.level.rawValue + 1) {
                // With no technique to name, go straight from the nudge to where to look.
                switch h.hint {
                case .unfinishedNotes, .clashingNotes: if next == .technique { next = .region }
                case .move(let m): if next == .technique && m.about == nil { next = .region }
                default: break
                }
                h.level = next; hint = h; noteHint(h)
                Metrics.hint(self, h)
            }
            return
        }
        guard mayMove() else { return }
        coach = nil
        highlighting = nil
        // Rereading the hint on an unchanged board isn't another hint.
        if let last = lastHint, last.values == values, last.notes == notes {
            hint = last.session
            noteHint(last.session)
            return
        }
        if spotlightActive, let target = spotlightTargets.first {
            showHint(.step(target, instances: 1))
        } else if readsFullNotes {
            showHint(HintEngine.hint(values: values, notes: notes, everNoted: journal.everNoted, givens: givens, solution: solution,
                                     solver: hintSolver, level: techniqueLevel ?? .beginner1, near: selected))
        } else if (0..<81).contains(where: isWrong) {
            showHint(.wrongValues((0..<81).filter(isWrong)))
        } else {
            plan(near: selected) { [weak self] move in
                withAnimation { self?.showHint(move.map(Hint.move) ?? .solved) }
            }
        }
    }

    /// Opens a new hint, at the nudge or as far along as the player had got with the same one.
    private func showHint(_ result: Hint) {
        journal.noteHint(at: elapsed())
        breakFirstRun()
        // The last hint, carried out only in part: finish it before moving on. Its technique may no
        // longer apply (half a Unique Rectangle breaks the rectangle), so a fresh search would find
        // a harder move instead. Only once the player got past the nudge, which points nowhere.
        if case .step = result, !spotlightActive, let last = lastHint, last.session.level > .nudge,
           case .step(let previous, _) = last.session.hint, let rest = previous.unfinished(values: values, notes: notes) {
            hint = HintSession(hint: .step(rest, instances: 1), level: last.session.level, unfinished: true)
            noteHint(hint!)
            Metrics.hint(self, hint!)
            return
        }
        let start: HintLevel
        switch result {
        case .step, .move, .unfinishedNotes, .clashingNotes: start = .nudge
        default: start = .answer
        }
        // The same step as last time (the board changed elsewhere): back to how far the player had got.
        let resumed = lastHint.flatMap { $0.session.hint.sameStep(as: result) ? $0.session.level : nil }
        hint = HintSession(hint: result, level: max(start, resumed ?? start))
        noteHint(hint!)
        Metrics.hint(self, hint!)
    }

    /// Applies what the current hint shows (fixes mistakes, restores notes or performs the step).
    func applyHint() {
        let t = trace("applyHint"); defer { t.end() }
        guard let h = hint else { return }
        // Wrong digits: go back to before the first of them, notes and all, for good (no redo).
        if case .wrongValues = h.hint, let n = undosToLastCorrect {
            journal.rewind(n, at: elapsed())
            historyMoved()
            return
        }
        var e = BoardEdit(journal, autoRemoveNotes: Prefs.autoRemoveNotes)
        var placed: Candidate?
        /// A restored note: a cell with no notes takes the style Fill gives it.
        func addNote(_ c: Candidate) {
            let s = e.cell(c.cell)
            e.addNote(c.digit, at: c.cell, style: s.notes == 0 ? newNoteKind : s.style)
        }
        switch h.hint {
        case .solved: break
        case .wrongValues(let cells):
            for c in cells { e.setValue(0, at: c) }
        case .missingCandidates(let cs):
            cs.forEach(addNote)
        case .unfinishedNotes(let u):
            u.additions.forEach(addNote)
        case .clashingNotes(let c):
            for x in c.notes { e.removeNote(x.digit, at: x.cell) }
        case .move(let m):
            e.apply(m, style: newNoteKind)
            if m.kind == .place { placed = m.items[0] }
        case .step(let s, _):
            for x in s.eliminations { e.removeNote(x.digit, at: x.cell) }
            for p in s.placements { e.place(p.digit, at: p.cell); placed = p }
        }
        let changes = e.changes
        if changes.isEmpty { hint = nil; return }
        commit(Action(source: .hint, command: .hint, changes: changes))
        // As after a digit from the pad: nothing selected or armed, so the next key arms its digit.
        if let p = placed, !isComplete {
            selected = nil
            armed = nil
            lastDigit = p.digit
            lastCell = p.cell
            flashes[p.cell] += 1
        }
    }
}

// MARK: Technique tracking

extension Game {
    nonisolated static let bottleneckSolver = HumanSolver()

    /// The solver behind move tracking and hints: in a campaign game, only the techniques the
    /// level may need, so hints never point past what the chapter has taught.
    var solver: HumanSolver { campaign.map { HumanSolver(allowing: $0.allowed) } ?? Game.bottleneckSolver }

    /// Whether hints take the notes on the board as every candidate (`HintEngine`), rather than planning with
    /// the few a player writes as they go (`GuidedSolve`): in a game that starts with them (drills,
    /// tutorials), or with the full-notes solving method.
    var readsFullNotes: Bool {
        journal.start.contains { $0.notes != 0 } || Prefs.solvingMethod == .fullNotes
    }

    /// The planner's solver (`GuidedSolve`): `solver`'s techniques, in the order a player with few notes finds them.
    var guideSolver: HumanSolver { .guide(allowing: campaign?.allowed) }

    /// The solver for hints that read full notes: `solver`'s techniques, in the full-notes order.
    var hintSolver: HumanSolver {
        campaign.map { HumanSolver(allowing: $0.allowed, method: .fullNotes) } ?? HumanSolver(method: .fullNotes)
    }

    /// Moves so far whose bottleneck was one of the campaign level's techniques.
    var focusUses: Int {
        guard let focus = campaign?.focus else { return 0 }
        return moves.filter { focus.contains($0.technique) }.count
    }

    /// Starts timing the first move (or, after a restore, the next one).
    fileprivate func startTracking() {
        progress = correctCount
        startSegment()
    }

    private var correctCount: Int { (0..<81).reduce(0) { $0 + (values[$1] != 0 && !isWrong($1) ? 1 : 0) } }

    /// Called after the board changes. A new correct digit the player (or a hint) made ends the
    /// move being worked on; any change in the correct digits starts the next one from the new
    /// position. `tracked` is false for undo, redo and auto-complete, which aren't moves.
    fileprivate func trackProgress(tracked: Bool, applied: Bool) {
        guard drill == nil else { return }
        let now = correctCount
        guard now != progress else { return }
        let advanced = now > progress
        progress = now
        if advanced && tracked { closeSegment(applied: applied) } else { segment = nil }
        startSegment()
    }

    private func startSegment() {
        guard !isComplete else { segment = nil; return }
        if drill != nil, drillState != .searching { segment = nil; return }
        // A move made with the guide on was shown its answer.
        segment = Segment(start: elapsed(), hintLevel: guided ? .answer : nil, values: (0..<81).map { isWrong($0) ? 0 : values[$0] },
                          drill: drill?.technique)
    }

    /// Records the move being worked on, crediting the cell the player filled: the easiest
    /// technique that places it directly, or else the hardest one needed on the way to it
    /// (`HumanSolver.placementTechnique`). Worked out in the background. `applied`: the hint's
    /// Apply made it.
    fileprivate func closeSegment(applied: Bool) {
        guard let s = segment else { return }
        segment = nil
        let at = elapsed()
        let filled = (0..<81).first { s.values[$0] == 0 && values[$0] != 0 && !isWrong($0) }
        let shuffled = shuffles.count
        let technique: Task<Technique?, Never>
        if let t = s.drill {
            technique = Task { t }
        } else {
            // A digit put back into a cell already credited is no new move; its time is dropped.
            if let filled { guard credited.insert(filled).inserted else { return } }
            let board = Board(Grid(cells: s.values))
            let solver = solver
            technique = Task.detached(priority: .utility) {
                filled.flatMap { solver.placementTechnique(board, cell: $0) } ?? solver.nextPlacementBottleneck(board)
            }
        }
        pendingMoves.append(Task { [weak self] in
            guard let t = await technique.value, let self else { return }
            let cell = filled.map { self.shuffles.dropFirst(shuffled).reduce($0) { $1.cell($0) } }
            self.moves.append(TechniqueMove(technique: t, seconds: max(0, at - s.start), at: at, mistakes: s.mistakes,
                                            hintLevel: s.hintLevel?.rawValue, applied: applied, cell: cell))
        })
    }

    /// A hint about the next step counts against the move being worked on.
    fileprivate func noteHint(_ h: HintSession) {
        switch h.hint {
        case .step: break
        case .move(let m) where !m.isFix: break
        default: return
        }
        // Read first: reading `segment` inside its own modify access is an exclusivity violation.
        guard var s = segment else { return }
        s.hintLevel = max(s.hintLevel ?? h.level, h.level)
        segment = s
    }

    /// Cells Finish filled: they have no moves, so the report says how many there were. Worked
    /// out from the journal's auto-complete actions still on the timeline.
    var autoFilled: Int {
        journal.timeline.prefix(journal.cursor).reduce(0) { n, i in
            guard case .action(let a) = journal.entries[i].kind, a.source == .autoComplete else { return n }
            return n + a.changes.filter { $0.cause == .direct && $0.after.value != 0 }.count
        }
    }

    /// Every move, once those still being computed are done, in the order they were made.
    func finishedMoves() async -> [TechniqueMove] {
        let pending = pendingMoves
        pendingMoves.removeAll()
        for t in pending { await t.value }
        return moves.sorted { $0.at < $1.at }
    }
}
