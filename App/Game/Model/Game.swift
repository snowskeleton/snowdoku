import Foundation
import Observation
import SudokuCore

@Observable @MainActor
final class Game {
    let id: UUID
    let puzzle: Grid
    let solution: Grid
    let givens: CellSet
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
    let imported: Bool
    /// Set for a technique drill: a mid-solve position whose next move is the drill's technique.
    let drill: Drill?
    /// Set for a campaign game (a level, or a drill of a chapter's drill round).
    let campaign: CampaignContext?
    var drillState: DrillState = .searching { didSet { traceSet("setDrillState", ["state": drillState.rawValue]) } }
    /// In a campaign drill round: whether this drill counted (set once its move is found).
    var campaignDrillClean: Bool?
    /// Every instance of the drill's technique in the starting position, computed in the background.
    private(set) var drillTargets: [Step] = []
    /// In a singles drill or lesson: the part of the board the question is about. Moves outside it
    /// are ignored, and a move inside it that isn't the answer bounces back with `coach` feedback.
    let spotlight: Spotlight?
    /// The coaching card over the controls: a spotlight's intro, or why a move wasn't the answer.
    var coach: Coach? { didSet { if coach == nil { traceSet("closeCoach") } } }

    private(set) var values: [UInt8] {
        didSet {
            for c in 0..<81 where values[c] != 0 { everNoted[c] = 0; filledNotes[c] = 0; unfilledNotes[c] = 0 }
            checkDrill(); trackProgress()
        }
    }
    private(set) var notes: [DigitMask] {
        didSet {
            for c in 0..<81 {
                everNoted[c] |= notes[c]
                // A note the player adds or removes is theirs now: a second Fill leaves it alone.
                if !restoringFill {
                    let changed = oldValue[c] ^ notes[c]
                    filledNotes[c] &= ~changed; unfilledNotes[c] &= ~changed
                }
            }
            checkDrill()
        }
    }
    /// Every note each cell has had since it last held a digit. Hints use it to tell notes the
    /// player hasn't finished (the answer was never noted) from ones they removed by mistake.
    private var everNoted: [DigitMask]
    /// The notes the last Fill added that the player hasn't added, removed or overwritten since.
    /// While there are any, Fill takes them back out instead (`fillNotes`).
    private(set) var filledNotes = Array(repeating: DigitMask(0), count: 81)
    /// The notes the last Unfill took back out, which the next Fill puts back instead of every
    /// candidate, so a note the player removed while they were up stays removed.
    private(set) var unfilledNotes = Array(repeating: DigitMask(0), count: 81)
    /// Set while Fill or undo writes notes, so the change isn't taken for the player's.
    private var restoringFill = false
    /// Whether Fill would now take back its notes instead of filling.
    var canUnfill: Bool { filledNotes.contains { $0 != 0 } }
    /// The Fill key's symbol: a filled grid to fill, an empty one to take the notes back out.
    var fillSymbol: String { canUnfill ? "square.grid.3x3" : "square.grid.3x3.middle.filled" }
    /// How each cell draws its notes (`NoteKind`), set by the note last added to it: cells in
    /// `centeredNotes` are centered, cells in `autoNotes` go by count, the rest use the grid.
    private(set) var centeredNotes = CellSet()
    private(set) var autoNotes = CellSet()
    /// The selected cell. Setting it (to anything) ends a multi-selection.
    var selected: Int? { didSet { multiSelection = CellSet(); traceSet("setSelected", ["cell": selected ?? -1]) } }
    /// Two or more cells selected by dragging with nothing armed (`selected` is the first of them).
    /// Pad digits, Erase and the note-style switch then apply to all of them at once.
    private(set) var multiSelection = CellSet()
    /// Every selected cell: the multi-selection, else the selected cell.
    var selectedCells: [Int] { multiSelection.isEmpty ? (selected.map { [$0] } ?? []) : multiSelection.array }
    var armed: ArmedDigit? {
        didSet { traceSet("setArmed", armed.map { ["digit": $0.digit, "small": $0.small, "kind": "\($0.kind)"] } ?? [:]) }
    }
    /// One-pad layout: what the pad enters.
    var padMode = PadMode.digits {
        // An armed digit follows the switch, so it keeps applying what the pad now shows.
        didSet {
            if let a = armed { armed = ArmedDigit(digit: a.digit, small: padMode != .digits, kind: padMode.noteKind(Prefs.noteNotation)) }
            if padMode != .digits { lastNoteMode = padMode }
            traceSet("setPadMode", ["mode": "\(padMode)"])
        }
    }
    /// With Smart Entry on, the pad is one set of big digits that enter notes, and Smart Entry turns
    /// an earned note into a digit: no Digits / Notes switch, no notes pad. Not in drills and lessons,
    /// which have no Smart Entry. Views read the setting through `@AppStorage` and `usesSmartPad(_:)`.
    var usesSmartPad: Bool { usesSmartPad(Prefs.smartEntry) }
    func usesSmartPad(_ smartEntry: Bool) -> Bool { smartEntry && drill == nil }
    /// The note mode a long-press switches back to from Digits.
    private var lastNoteMode = PadMode.notes
    /// Counts long-press mode switches, for their haptic.
    private(set) var entryModeSwitches = 0
    /// Digit just entered via a selected cell; keeps matching digits highlighted after the selection clears.
    var lastDigit: Int?
    /// Last selected cell, so arrow keys continue from it after the selection clears.
    private var lastCell: Int?
    private(set) var mistakes: Int
    private(set) var hintsUsed: Int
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
    /// Per-cell flash counters: bumping one makes that cell flash on and fade out. Each cell has its
    /// own so overlapping flashes (auto-complete's quick fills) fade independently.
    private(set) var flashes = Array(repeating: 0, count: 81)
    /// Bumped each time a digit is completed (for the haptic).
    private(set) var digitsCompleted = 0
    /// Bumped each time a spotlight bounces a move (for the haptic and the shake).
    private(set) var attempts = 0
    /// Bumped each time typo protection refuses a move (for the haptic).
    private(set) var refusals = 0
    /// A wrong digit the player hasn't been told about (`Prefs.delayMistakes`): it broke no rule
    /// when placed, so it isn't shown or counted until the player's next move, which it stops.
    /// Changing that cell first (a correction) lets it go uncounted.
    private(set) var unrevealed: Candidate?
    /// The wrong digit a move was stopped for. Drawn red in every mistake mode while it stays.
    private(set) var revealed: Candidate?
    /// The last move, if it placed this digit here: entering it again undoes it (`Prefs.reenterUndoes`).
    private var lastPlaced: Candidate?
    /// The notes the last move added (one tap, or a drag across cells). Tapping one of them takes
    /// it back out, even when it's earned, so a stray touch, or a drag that overshot, and a quick
    /// tap to clear it don't enter a digit.
    private var justNoted = Set<Candidate>()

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
    /// Set while undo, redo or auto-complete change the board, which aren't the player's moves.
    private var untracked = false
    /// Set while the hint's Apply button changes the board.
    private var applyingHint = false
    /// Moves whose technique is still being computed.
    private var pendingMoves: [Task<Void, Never>] = []
    /// Set once the moves have gone to the statistics, so they're counted once.
    var movesRecorded = false
    /// The player's opening run of one digit, for Game Center's hidden "first" achievements.
    private var firstRun: FirstDigitRun?
    /// The digit whose every missing copy the player placed before any other digit, note or hint.
    /// Set the moment the run is done; the puzzle needn't be finished.
    var digitFirst: Int? { firstRun?.done == true ? firstRun?.digit : nil }

    private var snapshot: BoardSnapshot {
        BoardSnapshot(values: values, notes: notes, centered: centeredNotes, auto: autoNotes, everNoted: everNoted, filled: filledNotes, unfilled: unfilledNotes)
    }
    private func restore(_ s: BoardSnapshot) {
        restoringFill = true; defer { restoringFill = false }
        values = s.values; notes = s.notes; centeredNotes = s.centered; autoNotes = s.auto
        if let e = s.everNoted { everNoted = e }
        filledNotes = s.filled ?? Array(repeating: 0, count: 81)
        unfilledNotes = s.unfilled ?? Array(repeating: 0, count: 81)
    }
    /// Saved with the game until it's solved, so undo reaches back past a relaunch.
    private var undoStack: [BoardSnapshot] = [] { didSet { revision += 1 } }
    private var redoStack: [BoardSnapshot] = []
    /// Bumped by every change to the undo history, which every edit makes: the game saves on it.
    private(set) var revision = 0

    init(_ p: GeneratedPuzzle, dailyKey: String? = nil, practice: Technique? = nil, imported: Bool = false) {
        id = UUID()
        puzzle = p.puzzle
        solution = p.solution
        givens = CellSet((0..<81).filter { p.puzzle[$0] != 0 })
        difficulty = p.rating.difficulty
        level = p.rating.level
        techniqueLevel = p.rating.techniqueLevel
        hardest = p.rating.hardest
        techniques = p.rating.techniques
        self.dailyKey = dailyKey
        self.practice = practice
        self.imported = imported
        values = p.puzzle.cells
        notes = Array(repeating: 0, count: 81)
        everNoted = Array(repeating: 0, count: 81)
        mistakes = 0
        hintsUsed = 0
        isComplete = false
        accumulated = 0
        resumedAt = Date.now
        drill = nil
        campaign = nil
        spotlight = nil
        moves = []
        refreshAutoComplete()
        startTracking()
    }

    /// Starts a campaign puzzle (already transformed), mid-solve with notes when it has them.
    init(campaign c: CampaignContext, puzzle p: CampaignPuzzle, solution: Grid) {
        id = UUID()
        puzzle = p.puzzle
        self.solution = solution
        givens = p.givens
        let ch = c.chapterInfo
        difficulty = ch?.lead.difficulty ?? .easy
        level = nil
        techniqueLevel = nil
        hardest = ch?.lead ?? .nakedSingle
        techniques = ch?.family ?? []
        dailyKey = nil
        practice = nil
        imported = false
        drill = nil
        campaign = c
        spotlight = nil
        values = (p.values ?? p.puzzle).cells
        notes = p.candidates ?? Array(repeating: 0, count: 81)
        everNoted = p.candidates ?? Array(repeating: 0, count: 81)
        mistakes = 0
        hintsUsed = 0
        isComplete = false
        accumulated = 0
        resumedAt = Date.now
        moves = []
        refreshAutoComplete()
        startTracking()
    }

    /// Starts a drill. `tracking` is false for the static examples on technique pages.
    init(drill d: Drill, solution: Grid, tracking: Bool = true, campaign c: CampaignContext? = nil, spotlight sp: Spotlight? = nil) {
        id = UUID()
        puzzle = d.puzzle
        self.solution = solution
        givens = d.givens
        difficulty = d.technique.difficulty
        level = nil
        // Hints find the drill's move: it's the next one at its technique's level.
        techniqueLevel = d.technique.level
        hardest = d.technique
        techniques = [d.technique]
        dailyKey = nil
        practice = d.technique
        imported = false
        drill = d
        campaign = c
        spotlight = sp
        values = d.values.cells
        notes = d.showsNotes ? d.candidates : Array(repeating: 0, count: 81)
        everNoted = d.showsNotes ? d.candidates : Array(repeating: 0, count: 81)
        mistakes = 0
        hintsUsed = 0
        isComplete = false
        accumulated = 0
        resumedAt = Date.now
        moves = []
        refreshAutoComplete()
        if sp != nil {
            // Singles are cheap to find, and a spotlight needs its answers before the first tap.
            drillTargets = d.targets()
            prepareSpotlight()
        }
        if tracking { if sp == nil { loadDrillTargets() }; startTracking() }
    }

    init(record r: GameRecord) {
        id = r.id
        puzzle = r.puzzle
        solution = r.solution
        givens = CellSet((0..<81).filter { r.puzzle[$0] != 0 })
        difficulty = r.difficulty
        level = r.level
        techniqueLevel = r.techniqueLevel
        hardest = r.hardest
        techniques = r.techniques
        dailyKey = r.dailyKey
        practice = r.practice
        imported = r.imported ?? false
        drill = r.drill
        campaign = r.campaign
        spotlight = r.spotlight
        drillState = r.drillState ?? .searching
        values = r.values
        notes = r.notes
        // Older saves don't know: count any missing answer as an unfinished note.
        everNoted = r.everNoted ?? r.notes
        centeredNotes = r.centeredNotes ?? CellSet()
        autoNotes = r.autoNotes ?? CellSet()
        filledNotes = r.filledNotes ?? Array(repeating: 0, count: 81)
        unfilledNotes = r.unfilledNotes ?? Array(repeating: 0, count: 81)
        mistakes = r.mistakes
        hintsUsed = r.hintsUsed
        isComplete = r.completed
        accumulated = r.elapsed
        resumedAt = r.completed ? nil : Date.now
        moves = r.moves ?? []
        firstRun = r.firstRun
        unrevealed = r.unrevealed
        undoStack = r.undo ?? []
        redoStack = r.redo ?? []
        refreshAutoComplete()
        if let d = drill, drillState == .searching {
            if spotlight != nil { drillTargets = d.targets(); prepareSpotlight() } else { loadDrillTargets() }
        }
        startTracking()
    }

    var record: GameRecord {
        GameRecord(id: id, puzzle: puzzle, solution: solution, values: values, notes: notes, centeredNotes: centeredNotes, autoNotes: autoNotes, elapsed: elapsed(),
                   mistakes: mistakes, hintsUsed: hintsUsed, difficulty: difficulty, level: level, techniqueLevel: techniqueLevel, hardest: hardest,
                   techniques: techniques, dailyKey: dailyKey, practice: practice, completed: isComplete,
                   drill: drill, drillState: drill == nil ? nil : drillState, moves: moves, campaign: campaign,
                   spotlight: spotlight, firstRun: firstRun, unrevealed: unrevealed,
                   undo: isComplete ? nil : undoStack, redo: isComplete ? nil : redoStack,
                   everNoted: isComplete ? nil : everNoted,
                   filledNotes: isComplete || !canUnfill ? nil : filledNotes,
                   unfilledNotes: isComplete || !unfilledNotes.contains(where: { $0 != 0 }) ? nil : unfilledNotes,
                   imported: imported ? true : nil)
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
    }
    func resumeClock() {
        if resumedAt == nil && !isComplete { resumedAt = Date.now }
    }
    var isPaused: Bool { resumedAt == nil }

    // MARK: Queries

    func isGiven(_ c: Int) -> Bool { givens.contains(c) }
    func value(_ c: Int) -> Int { Int(values[c]) }
    func isWrong(_ c: Int) -> Bool { values[c] != 0 && Int(values[c]) != solution[c] }
    /// A wrong digit still waiting for the player's next move before it's shown (`unrevealed`).
    func isUnrevealed(_ c: Int) -> Bool { unrevealed.map { $0.cell == c && values[c] == UInt8($0.digit) } ?? false }
    /// A wrong digit a move was stopped for (`revealed`), still on the board.
    func isRevealed(_ c: Int) -> Bool { revealed.map { $0.cell == c && values[c] == UInt8($0.digit) } ?? false }

    /// Cells whose value repeats in one of their houses.
    var conflicts: Set<Int> {
        var out = Set<Int>()
        for h in Geometry.houses {
            var seen: [Int: Int] = [:]
            for c in h where values[c] != 0 {
                if let other = seen[Int(values[c])] { out.insert(c); out.insert(other) } else { seen[Int(values[c])] = c }
            }
        }
        return out
    }

    func remaining(_ d: Int) -> Int { 9 - values.reduce(0) { $0 + ($1 == UInt8(d) ? 1 : 0) } }

    /// How many undos reach the last board with no wrong digit on it, or nil when there's none
    /// to go back to (the board is right, or the undo history doesn't reach that far, as after a relaunch).
    var undosToLastCorrect: Int? {
        guard (0..<81).contains(where: isWrong) else { return nil }
        let correct: ([UInt8]) -> Bool = { v in (0..<81).allSatisfy { v[$0] == 0 || Int(v[$0]) == self.solution[$0] } }
        guard let i = undoStack.lastIndex(where: { correct($0.values) }) else { return nil }
        return undoStack.count - i
    }

    var canUndo: Bool { !undoStack.isEmpty }
    var canRedo: Bool { !redoStack.isEmpty }

    // MARK: Editing

    private func pushUndo() {
        undoStack.append(snapshot)
        if undoStack.count > 500 { undoStack.removeFirst() }
        redoStack.removeAll()
        hint = nil
        lastPlaced = nil
        justNoted = []
    }

    func undo() {
        let t = trace("undo"); defer { t.end() }
        guard !autoCompleting, let s = undoStack.popLast() else { return }
        redoStack.append(snapshot)
        untracked = true
        restore(s)
        untracked = false
        hint = nil
        lastPlaced = nil
        justNoted = []
        // Undoing the unrevealed digit is a correction: it's never counted.
        if let u = unrevealed, values[u.cell] != UInt8(u.digit) { unrevealed = nil }
        refreshAutoComplete()
    }

    func redo() {
        let t = trace("redo"); defer { t.end() }
        guard !autoCompleting, let s = redoStack.popLast() else { return }
        undoStack.append(snapshot)
        untracked = true
        restore(s)
        untracked = false
        hint = nil
        lastPlaced = nil
        justNoted = []
        refreshAutoComplete()
    }

    // MARK: Input

    /// Tapping a cell applies the armed digit, or toggles selection.
    /// `asNote`: shift-click, which enters the armed digit as a note whichever pad it was armed from.
    func tapCell(_ c: Int, asNote: Bool = false) {
        let t = trace("tapCell", ["cell": c, "asNote": asNote]); defer { t.end() }
        guard !autoCompleting, inSpotlight(c) else { return }
        if let a = armed {
            if a.small && usesSmartPad && values[c] == UInt8(a.digit) { place(a.digit, at: c) }
            else if a.small { toggleNote(a.digit, at: c, kind: a.kind) }
            else if asNote { toggleNote(a.digit, at: c, kind: Prefs.noteNotation.kind) }
            else { place(a.digit, at: c) }
            return
        }
        // Tapping a cell of a multi-selection selects just that cell.
        selected = selected == c && multiSelection.isEmpty ? nil : c
        lastCell = c
        lastDigit = nil
    }

    /// Tapping a pad digit (or typing it): with a selected cell, enter it there;
    /// otherwise arm the digit so it can be applied to many cells. Tapping the armed digit disarms it.
    /// `kind`: how an added note is drawn (the one-pad mode, or the Manual / Auto setting).
    func tapDigit(_ d: Int, small: Bool, kind: NoteKind = .grid) {
        let t = trace("tapDigit", ["digit": d, "small": small, "kind": "\(kind)"]); defer { t.end() }
        guard !autoCompleting else { return }
        if !multiSelection.isEmpty {
            applyToSelection(d, kind: small ? kind : Prefs.noteNotation.kind)
            return
        }
        if let c = selected {
            if small && usesSmartPad && values[c] == UInt8(d) {
                // The smart pad has no Digits mode: its digit on a cell holding it takes it out.
                place(d, at: c)
            } else if small {
                toggleNote(d, at: c, kind: kind)
            } else {
                // A value finishes with that cell: clear the selection so the next digit tap arms a digit.
                place(d, at: c)
                // A move the spotlight bounced leaves the cell selected for another try.
                if values[c] != 0 || !spotlightActive { selected = nil }
                lastDigit = values[c] != 0 ? d : nil
            }
            return
        }
        lastDigit = nil
        let a = ArmedDigit(digit: d, small: small, kind: small ? kind : .grid)
        armed = armed == a ? nil : a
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
        if values[c] == UInt8(d) {
            // Entering the digit just placed takes the placement back, notes and all.
            guard mayMove(touching: [c]) else { return }
            if Prefs.reenterUndoes, lastPlaced == Candidate(c, d), canUndo { undo(); return }
            pushUndo()
            values[c] = 0
            return
        }
        // Typo protection: a value never replaces another; the player clears the cell first.
        if values[c] != 0 && Prefs.protectValues { refuse(c); return }
        guard mayMove(touching: [c]) else { return }
        pushUndo()
        writeValue(d, at: c)
        lastPlaced = Candidate(c, d)
    }

    private func writeValue(_ d: Int, at c: Int) {
        if revealed?.cell == c { revealed = nil }
        values[c] = UInt8(d)
        notes[c] = 0
        if Prefs.autoRemoveNotes {
            let bit = ~Mask.bit(d)
            for p in Geometry.peers[c] { notes[p] &= bit }
        }
        if d != solution[c] {
            // A slip that breaks no rule waits for the player's next move (`unrevealed`).
            if delaysMistakes && unrevealed == nil && !conflicts.contains(c) {
                unrevealed = Candidate(c, d)
            } else {
                mistakes += 1; segment?.mistakes += 1
            }
        }
        // A later digit that clashes with the unrevealed one makes it plain: count it now.
        if let u = unrevealed, u.cell != c, conflicts.contains(u.cell) {
            unrevealed = nil
            mistakes += 1; segment?.mistakes += 1
        }
        trackFirstRun(d, at: c)
        flashIfCompleted(d)
        checkComplete()
    }

    // MARK: Typo protection

    /// Mistakes wait a move only when the player would be told about them, and never in a spotlight
    /// question, which bounces wrong digits itself.
    private var delaysMistakes: Bool { Prefs.delayMistakes && Prefs.mistakeMode != .off && !spotlightActive }

    /// Called before every move. With a wrong digit still unrevealed, the move doesn't happen:
    /// the digit is counted and shown instead, and the player sees it before going on. A move
    /// that changes that cell (`touching`) is a correction, and goes ahead with nothing counted.
    private func mayMove(touching cells: [Int] = []) -> Bool {
        guard let u = unrevealed else { return true }
        unrevealed = nil
        guard values[u.cell] == UInt8(u.digit), !cells.contains(u.cell) else { return true }
        revealed = u
        mistakes += 1
        segment?.mistakes += 1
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
        guard !untracked else { return }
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
        guard !untracked, firstRun?.done != true else { return }
        firstRun = FirstDigitRun(digit: firstRun?.digit ?? 0, broken: true)
    }

    /// Right-click: remove the armed digit's note from a cell (never adds one).
    func removeArmedNote(at c: Int) {
        let t = trace("removeArmedNote", ["cell": c]); defer { t.end() }
        guard !autoCompleting, let a = armed, notes[c] & Mask.bit(a.digit) != 0 else { return }
        toggleNote(a.digit, at: c, confirms: false)
    }

    // MARK: Drags and multi-selection

    /// One note applied to many cells, by a drag with a digit armed or to a multi-selection. It
    /// either adds or removes everywhere (decided up front), and it is one undo step.
    private struct Edit {
        var digit: Int
        var kind: NoteKind
        var adding: Bool
        var pushedUndo = false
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
    }
    private var stroke: Stroke?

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
            armed = ArmedDigit(digit: a.digit, small: true, kind: Prefs.noteNotation.kind)
            entryModeSwitches += 1
        }
    }

    /// Applies the drag to `c`, once per cell per drag.
    func extendStroke(to c: Int) {
        let t = trace("extendStroke", ["cell": c]); defer { t.end() }
        guard var s = stroke, !isComplete, !s.visited.contains(c) else { return }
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
        if s.visited.isEmpty { tapCell(s.start) }
    }

    /// A pad digit with several cells selected, always as a note (a big digit too: a value goes in
    /// one cell at a time). It is added to every empty selected cell unless all of them have it, in
    /// which case it is removed from all.
    private func applyToSelection(_ d: Int, kind: NoteKind) {
        guard !isComplete else { return }
        let cells = multiSelection.array
        let bit = Mask.bit(d)
        let adding = cells.contains { values[$0] == 0 && notes[$0] & bit == 0 }
        var e = Edit(digit: d, kind: kind, adding: adding)
        for c in cells { apply(&e, to: c) }
    }

    private func apply(_ e: inout Edit, to c: Int) {
        let bit = Mask.bit(e.digit)
        let changes = values[c] == 0 && (notes[c] & bit != 0) != e.adding
        guard changes, !e.stopped, !isComplete, inSpotlight(c) else { return }
        // Only before the edit's first change: a wrong digit it placed itself doesn't stop it.
        if !e.pushedUndo {
            guard mayMove(touching: [c]) else { e.stopped = true; return }
            pushUndo(); e.pushedUndo = true
        }
        breakFirstRun()
        notes[c] ^= bit
        if e.adding { setNoteKind(e.kind, at: c); justNoted.insert(Candidate(c, e.digit)) }
    }

    /// Long-press on a cell: switch between entering values and notes. With one pad, Digits and the
    /// last note mode (Notes or Center) trade places; with two, the armed digit moves to the other pad
    /// (with nothing armed there's no mode to switch).
    func switchEntryMode(onePad: Bool) {
        let t = trace("switchEntryMode", ["onePad": onePad]); defer { t.end() }
        // The smart pad only enters notes: there's no mode to switch.
        guard !autoCompleting, !isComplete, !usesSmartPad else { return }
        if onePad {
            padMode = padMode == .digits ? lastNoteMode : .digits
        } else if let a = armed {
            armed = ArmedDigit(digit: a.digit, small: !a.small, kind: a.small ? .grid : Prefs.noteNotation.kind)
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
        pushUndo()
        for c in cells { setNoteKind(kind, at: c) }
    }

    func noteKind(_ c: Int) -> NoteKind {
        centeredNotes.contains(c) ? .center : autoNotes.contains(c) ? .auto : .grid
    }

    /// Whether the cell's notes are drawn centered right now.
    func drawsCentered(_ c: Int) -> Bool {
        switch noteKind(c) {
        case .grid: false
        case .center: true
        case .auto: notes[c].nonzeroBitCount <= 3
        }
    }

    private func setNoteKind(_ k: NoteKind, at c: Int) {
        centeredNotes.remove(c); autoNotes.remove(c)
        switch k {
        case .grid: break
        case .center: centeredNotes.insert(c)
        case .auto: autoNotes.insert(c)
        }
    }

    /// Adding a note also sets how the cell draws its notes. `confirms`: tapping a note the
    /// player's notes have earned enters it as a digit instead (`smartEnter`); right-click,
    /// which only ever removes, passes false.
    func toggleNote(_ d: Int, at c: Int, kind: NoteKind = .grid, confirms: Bool = true) {
        let t = trace("toggleNote", ["digit": d, "cell": c, "kind": "\(kind)", "confirms": confirms]); defer { t.end() }
        guard !isComplete, values[c] == 0, inSpotlight(c), mayMove() else { return }
        if confirms && smartEnter(d, at: c) { return }
        pushUndo()
        breakFirstRun()
        notes[c] ^= Mask.bit(d)
        if notes[c] & Mask.bit(d) != 0 { setNoteKind(kind, at: c); justNoted = [Candidate(c, d)] }
    }

    /// "Smart Entry": tapping the last note left, in its cell or of its digit in a row,
    /// column or box, once the player's notes or the board rule out the rest (`SmartEntry`),
    /// enters it as a digit, as if typed, instead of removing it. Only the tapped cell, and only
    /// on a tap: nothing fills by itself, and a note the previous move added comes back out
    /// (`justNoted`) unless the placed digits alone force it (`SmartEntry.isForced`), as a stray
    /// note can't be wrong there. Off in drills, which check one move themselves.
    private func smartEnter(_ d: Int, at c: Int) -> Bool {
        guard Prefs.smartEntry, drill == nil,
              notes[c] & Mask.bit(d) != 0,
              SmartEntry.isForced(d, at: c, values: values)
                || !justNoted.contains(Candidate(c, d)) && SmartEntry.isEarned(d, at: c, values: values, notes: notes, everNoted: everNoted)
        else { return false }
        pushUndo()
        writeValue(d, at: c)
        lastPlaced = Candidate(c, d)
        return true
    }

    func erase() {
        let t = trace("erase"); defer { t.end() }
        guard !isComplete, !autoCompleting else { return }
        let cells = selectedCells.filter { !isGiven($0) && (values[$0] != 0 || notes[$0] != 0) }
        guard !cells.isEmpty, mayMove(touching: cells) else { return }
        pushUndo()
        for c in cells {
            if values[c] != 0 { values[c] = 0 } else { notes[c] = 0 }
        }
        refreshAutoComplete()
    }

    /// The Fill key: fills every empty cell with all candidates that don't conflict with placed
    /// values. Pressed again, it takes back the notes it added that the player hasn't touched
    /// since, leaving every note and digit the player entered, before or after. Pressed a third
    /// time, it puts back exactly what it took (`unfilledNotes`), less what a placed digit now
    /// rules out, so the board is as it was before Unfill.
    func fillNotes() {
        let t = trace("fillNotes"); defer { t.end() }
        guard !isComplete, mayMove() else { return }
        pushUndo()
        restoringFill = true; defer { restoringFill = false }
        if canUnfill {
            for c in 0..<81 where filledNotes[c] != 0 { notes[c] &= ~filledNotes[c] }
            unfilledNotes = filledNotes
            filledNotes = Array(repeating: 0, count: 81)
        } else if unfilledNotes.contains(where: { $0 != 0 }) {
            breakFirstRun()
            let kind = Prefs.noteNotation.kind
            for c in 0..<81 where values[c] == 0 && unfilledNotes[c] != 0 {
                let back = unfilledNotes[c] & candidates(at: c) & ~notes[c]
                if notes[c] == 0 && back != 0 { setNoteKind(kind, at: c) }
                notes[c] |= back
                filledNotes[c] = back
            }
            unfilledNotes = Array(repeating: 0, count: 81)
        } else {
            writeAllCandidates()
        }
    }

    /// Long-press on Fill: fills every candidate, even when Fill would take its notes back.
    func fillAllNotes() {
        let t = trace("fillAllNotes"); defer { t.end() }
        guard !isComplete, mayMove() else { return }
        pushUndo()
        restoringFill = true; defer { restoringFill = false }
        writeAllCandidates()
        unfilledNotes = Array(repeating: 0, count: 81)
    }

    /// Long-press on Fill: removes every note on the board, the player's included. One undo step.
    func clearAllNotes() {
        let t = trace("clearAllNotes"); defer { t.end() }
        guard !isComplete, notes.contains(where: { $0 != 0 }), mayMove() else { return }
        pushUndo()
        restoringFill = true; defer { restoringFill = false }
        notes = Array(repeating: 0, count: 81)
        filledNotes = Array(repeating: 0, count: 81)
        unfilledNotes = Array(repeating: 0, count: 81)
    }

    /// The digits no placed peer rules out.
    private func candidates(at c: Int) -> DigitMask {
        var m = Mask.all
        for p in Geometry.peers[c] where values[p] != 0 { m &= ~Mask.bit(Int(values[p])) }
        return m
    }

    /// Every empty cell gets every candidate the placed digits allow. The notes it adds become
    /// Fill's (`filledNotes`), alongside any of Fill's the player hasn't touched.
    private func writeAllCandidates() {
        breakFirstRun()
        // Cells that had no notes get the Manual / Auto notation; cells with notes keep theirs.
        let kind = Prefs.noteNotation.kind
        for c in 0..<81 where values[c] == 0 && notes[c] == 0 { setNoteKind(kind, at: c) }
        for c in 0..<81 where values[c] == 0 {
            let m = candidates(at: c)
            filledNotes[c] = (filledNotes[c] | m & ~notes[c]) & m
            notes[c] = m
        }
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
        if values == solution.cells {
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

    /// Fills the rest of the board, one cell at a time unless `animated` is false.
    func autoComplete(animated: Bool) async {
        let t = trace("autoComplete", ["animated": animated]); defer { t.end() }
        guard let placements = remainingPlacements() else { return }
        pushUndo()
        pauseClock()
        autoCompleting = true
        untracked = true
        canAutoComplete = false
        selected = nil
        armed = nil
        lastDigit = nil
        for p in placements {
            values[p.cell] = UInt8(p.digit)
            notes[p.cell] = 0
            // Flash just this cell rather than highlighting every cell with the digit.
            flashes[p.cell] += 1
            flashIfCompleted(p.digit)
            // Slow enough to watch each cell fill in.
            if animated { try? await Task.sleep(for: .milliseconds(500)) }
        }
        autoCompleting = false
        untracked = false
        checkComplete()
    }

    #if DEBUG
    /// Test hook: fill every empty cell from the solution except the last `leaving` ones.
    /// Fills all but `leaving` empty cells from the solution. With `ones`, the cells left are ones
    /// whose answer is 1 where possible, so a UI test that tries digits in order solves at once.
    func debugPrefill(leaving: Int, wrong: Bool, ones: Bool = false) {
        var empties = (0..<81).filter { values[$0] == 0 }
        if ones { empties = empties.filter { solution[$0] != 1 } + empties.filter { solution[$0] == 1 } }
        untracked = true
        for c in empties.dropLast(leaving) { values[c] = UInt8(solution[c]) }
        if wrong, let c = empties.first { values[c] = UInt8(solution[c] % 9 + 1) }
        untracked = false
        refreshAutoComplete()
    }
    #endif

    // MARK: Drills

    private func loadDrillTargets() {
        guard let drill else { return }
        Task {
            drillTargets = await Task.detached(priority: .userInitiated) { drill.targets() }.value
            checkDrill()
        }
    }

    /// The target the player has carried out: its placements made and its eliminations gone from
    /// the notes (or the cell filled with a different digit).
    var drillFoundStep: Step? {
        drillTargets.first { s in
            (spotlight?.accepts(s) ?? true)
                && s.placements.allSatisfy { values[$0.cell] == UInt8($0.digit) }
                && s.eliminations.allSatisfy { e in
                    values[e.cell] == 0 ? notes[e.cell] & Mask.bit(e.digit) == 0 : values[e.cell] != UInt8(e.digit)
                }
        }
    }

    private func checkDrill() {
        guard drill != nil, drillState == .searching, drillFoundStep != nil else { return }
        drillState = .found
        coach = nil
        closeSegment()
    }

    // MARK: Spotlight

    /// A question of a campaign lesson round.
    var isLesson: Bool {
        if case .lesson = campaign?.step { return true }
        return false
    }

    /// The spotlight still limits moves: until its question is answered.
    var spotlightActive: Bool { spotlight != nil && drill != nil && drillState == .searching }

    /// Whether the player may act on a cell (always, unless a spotlight leaves it out).
    func inSpotlight(_ c: Int) -> Bool { !spotlightActive || spotlight!.cells.contains(c) }

    /// The answers to the spotlight's question.
    var spotlightTargets: [Step] { spotlight.map { sp in drillTargets.filter(sp.accepts) } ?? [] }

    /// Arms the named digit or selects the named cell, and shows the intro for an exact question.
    private func prepareSpotlight() {
        guard let sp = spotlight, drillState == .searching else { return }
        if let c = sp.cell { selected = c }
        if let d = sp.digit, sp.cell == nil { armed = ArmedDigit(digit: d, small: false, kind: .grid) }
        if let intro = sp.intro { coach = .intro(intro) }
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
        if d != solution[c] { mistakes += 1; segment?.mistakes += 1 }
        coach = .feedback(feedback, cell: c)
        attempts += 1
    }

    // MARK: Hints

    /// First press computes a hint at the nudge level; later presses reveal more.
    func requestHint() {
        let t = trace("requestHint"); defer { t.end() }
        guard !isComplete else { return }
        if var h = hint {
            if var next = HintLevel(rawValue: h.level.rawValue + 1) {
                // Unfinished notes have no technique to name: from the nudge, go straight to the box.
                if case .unfinishedNotes = h.hint, next == .technique { next = .region }
                h.level = next; hint = h; noteHint(h)
            }
            return
        }
        guard mayMove() else { return }
        coach = nil
        // Rereading the hint on an unchanged board isn't another hint.
        if let last = lastHint, last.values == values, last.notes == notes {
            hint = last.session
            noteHint(last.session)
            return
        }
        let result: Hint
        if spotlightActive, let target = spotlightTargets.first {
            result = .step(target, instances: 1)
        } else {
            result = HintEngine.hint(values: values, notes: notes, everNoted: everNoted, givens: givens, solution: solution,
                                     solver: solver, level: techniqueLevel ?? .beginner1, near: selected)
        }
        hintsUsed += 1
        breakFirstRun()
        let start: HintLevel
        switch result {
        case .step, .unfinishedNotes: start = .nudge
        default: start = .answer
        }
        // The same step as last time (the board changed elsewhere): back to how far the player had got.
        let resumed = lastHint.flatMap { $0.session.hint.sameStep(as: result) ? $0.session.level : nil }
        hint = HintSession(hint: result, level: max(start, resumed ?? start))
        noteHint(hint!)
    }

    /// Applies what the current hint shows (fixes mistakes, restores notes or performs the step).
    func applyHint() {
        let t = trace("applyHint"); defer { t.end() }
        guard let h = hint else { return }
        // Wrong digits: go back to before the first of them, notes and all, when undo reaches that far.
        if case .wrongValues = h.hint, let n = undosToLastCorrect {
            hint = nil
            for _ in 0..<n { undo() }
            return
        }
        pushUndo()
        applyingHint = true
        defer { applyingHint = false }
        switch h.hint {
        case .solved: break
        case .wrongValues(let cells):
            for c in cells { values[c] = 0 }
        case .missingCandidates(let cs):
            for c in cs { notes[c.cell] |= Mask.bit(c.digit) }
        case .unfinishedNotes(let u):
            for c in u.additions { notes[c.cell] |= Mask.bit(c.digit) }
        case .step(let s, _):
            for e in s.eliminations { notes[e.cell] &= ~Mask.bit(e.digit) }
            for p in s.placements {
                values[p.cell] = UInt8(p.digit)
                notes[p.cell] = 0
                if Prefs.autoRemoveNotes {
                    for q in Geometry.peers[p.cell] { notes[q] &= ~Mask.bit(p.digit) }
                }
                selected = p.cell
                flashIfCompleted(p.digit)
            }
            checkComplete()
        }
        hint = nil
    }
}

// MARK: Technique tracking

extension Game {
    nonisolated static let bottleneckSolver = HumanSolver()

    /// The solver behind move tracking and hints: in a campaign game, only the techniques the
    /// level may need, so hints never point past what the chapter has taught.
    var solver: HumanSolver { campaign.map { HumanSolver(allowing: $0.allowed) } ?? Game.bottleneckSolver }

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

    /// Called whenever the values change. A new correct digit ends the move being worked on;
    /// any change in the correct digits starts the next one from the new position.
    fileprivate func trackProgress() {
        guard drill == nil else { return }
        let now = correctCount
        guard now != progress else { return }
        let advanced = now > progress
        progress = now
        if advanced && !untracked { closeSegment() } else { segment = nil }
        startSegment()
    }

    private func startSegment() {
        guard !isComplete else { segment = nil; return }
        if drill != nil, drillState != .searching { segment = nil; return }
        segment = Segment(start: elapsed(), values: (0..<81).map { isWrong($0) ? 0 : values[$0] },
                          drill: drill?.technique)
    }

    /// Records the move being worked on, crediting the cell the player filled: the easiest
    /// technique that places it directly, or else the hardest one needed on the way to it
    /// (`HumanSolver.placementTechnique`). Worked out in the background.
    fileprivate func closeSegment() {
        guard let s = segment else { return }
        segment = nil
        let at = elapsed()
        let applied = applyingHint
        let technique: Task<Technique?, Never>
        if let t = s.drill {
            technique = Task { t }
        } else {
            let filled = (0..<81).first { s.values[$0] == 0 && values[$0] != 0 && !isWrong($0) }
            let board = Board(Grid(cells: s.values))
            let solver = solver
            technique = Task.detached(priority: .utility) {
                filled.flatMap { solver.placementTechnique(board, cell: $0) } ?? solver.nextPlacementBottleneck(board)
            }
        }
        pendingMoves.append(Task { [weak self] in
            guard let t = await technique.value, let self else { return }
            self.moves.append(TechniqueMove(technique: t, seconds: max(0, at - s.start), at: at, mistakes: s.mistakes,
                                            hintLevel: s.hintLevel?.rawValue, applied: applied))
        })
    }

    /// A hint about the next step counts against the move being worked on.
    fileprivate func noteHint(_ h: HintSession) {
        guard case .step = h.hint else { return }
        // Read first: reading `segment` inside its own modify access is an exclusivity violation.
        guard var s = segment else { return }
        s.hintLevel = max(s.hintLevel ?? h.level, h.level)
        segment = s
    }

    /// Every move, once those still being computed are done, in the order they were made.
    func finishedMoves() async -> [TechniqueMove] {
        let pending = pendingMoves
        pendingMoves.removeAll()
        for t in pending { await t.value }
        return moves.sorted { $0.at < $1.at }
    }
}
