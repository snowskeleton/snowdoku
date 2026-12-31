/// Progressive hint levels, from a gentle nudge to the full answer.
public enum HintLevel: Int, CaseIterable, Comparable, Sendable {
    /// "There's something to find."
    case nudge
    /// Names the technique, not where it is.
    case technique
    /// Points at the houses/area to look in.
    case region
    /// Highlights the pattern cells.
    case pattern
    /// Shows the deduction.
    case answer

    public static func < (a: HintLevel, b: HintLevel) -> Bool { a.rawValue < b.rawValue }
}

public enum Hint: Sendable {
    case solved
    /// Cells whose entered value disagrees with the solution.
    case wrongValues([Int])
    /// Notes that break a rule: the digit is already placed in the note's row, column or box.
    case clashingNotes(ClashingNotes)
    /// The player removed a candidate that is actually the answer.
    case missingCandidates([Candidate])
    /// Some cells' notes never had their answer: the player hasn't finished noting them.
    case unfinishedNotes(UnfinishedNotes)
    /// The next move on a board without full notes (`GuidedSolve`).
    case move(GuideMove)
    /// The next step, on a board with full notes, and how many distinct instances of its technique the position has
    /// (1 for chains and forcing, which aren't searched exhaustively).
    case step(Step, instances: Int)
}

public enum HintEngine {
    /// Produces a hint for a board whose notes are its candidates (full notes), or one read
    /// without notes. Hints for a board that isn't noted in full are moves (`GuidedSolve`).
    /// - Parameters:
    ///   - values: the player's entered digits (0 = empty), including givens.
    ///   - notes: the player's pencil marks, or nil to use computed candidates.
    ///   - everNoted: every note each cell has had since it last held a digit, so a missing answer
    ///     the player never noted (unfinished notes) isn't mistaken for one they removed. Nil
    ///     counts every missing answer as removed.
    ///   - level: the puzzle's level (`Rating.techniqueLevel`): the hint is the move the solver
    ///     would make with that level's techniques, in its solve order, and goes beyond the level
    ///     only if nothing within it applies (the player's own notes can make that happen).
    ///   - near: the selected cell, if any: when the next technique applies in several places,
    ///     the hint shows the one closest to it.
    public static func hint(values: [UInt8], notes: [DigitMask]?, everNoted: [DigitMask]? = nil,
                            givens: CellSet, solution: Grid, solver: HumanSolver = HumanSolver(),
                            level: Level = .beginner1, near: Int? = nil) -> Hint {
        let wrong = (0..<81).filter { values[$0] != 0 && Int(values[$0]) != solution[$0] }
        if !wrong.isEmpty { return .wrongValues(wrong) }
        if !values.contains(0) { return .solved }

        if let notes, let clashing = ClashingNotes(values: values, notes: notes, near: near) {
            return .clashingNotes(clashing)
        }

        var board = Board(Grid(cells: values))
        board = Board(values: values, candidates: board.candidates, givens: givens)
        if let notes {
            let missing = (0..<81).filter { values[$0] == 0 && notes[$0] != 0 && notes[$0] & Mask.bit(solution[$0]) == 0 }
            let removed = missing.filter { c in everNoted.map { $0[c] & Mask.bit(solution[c]) != 0 } ?? true }
            if !removed.isEmpty { return .missingCandidates(removed.map { Candidate($0, solution[$0]) }) }
            if !missing.isEmpty, let everNoted {
                return .unfinishedNotes(UnfinishedNotes(cells: missing, notes: notes, everNoted: everNoted,
                                                        candidates: board.candidates, near: near))
            }
            // Respect the player's eliminations: intersect computed candidates with their notes.
            let merged = (0..<81).map { notes[$0] == 0 ? board.candidates[$0] : board.candidates[$0] & notes[$0] }
            board = Board(values: values, candidates: merged, givens: givens)
        }
        if let s = solver.nextStep(board, level: level) {
            return instances(of: s, board, solver: solver, near: near)
        }
        let c = board.emptyCells.min { board.candidates[$0].nonzeroBitCount < board.candidates[$1].nonzeroBitCount }!
        return .step(Step(.bruteForce, placements: [Candidate(c, solution[c])], houses: Geometry.housesOfCell[c],
                          highlights: [Highlight(c, solution[c], .pattern)],
                          explanation: "No technique works here. \(Geometry.cellName(c)) is \(solution[c])."), instances: 1)
    }

    /// Counts the distinct instances of `step`'s technique and picks the one nearest `near`.
    /// Chains and forcing keep the solver's own (simplest) pick and count as one.
    static func instances(of step: Step, _ board: Board, solver: HumanSolver, near: Int?) -> Hint {
        guard let strategy = solver.strategies.first(where: { $0.technique == step.technique }), !strategy.ranked else {
            return .step(step, instances: 1)
        }
        var seen = Set<[Int]>()
        let all = solver.allSteps(board, technique: step.technique).filter { seen.insert($0.conclusionKey).inserted }
        guard all.count > 1 else { return .step(step, instances: 1) }
        guard let near else { return .step(step, instances: all.count) }
        func distance(_ s: Step) -> Int {
            s.targetCells.array.map { c in abs(c / 9 - near / 9) + abs(c % 9 - near % 9) }.min() ?? 99
        }
        let nearest = all.min { distance($0) < distance($1) } ?? step
        return .step(nearest, instances: all.count)
    }
}

/// Notes whose digit is already placed in the same row, column or box: a rule any player can check
/// by eye. The hint narrows from "a note" to the house the clash is in, then the note and the
/// placed digit it clashes with. Applying it removes every such note on the board.
public struct ClashingNotes: Sendable, Equatable {
    /// Every note on the board that clashes with a placed digit.
    public let notes: [Candidate]
    /// The note the hint points at (the one nearest the selected cell).
    public let note: Candidate
    /// The cell holding the same digit, and the house it shares with the note's cell.
    public let placed: Int
    public let house: Int

    /// Nil when no note clashes. `near` is the selected cell, if any.
    init?(values: [UInt8], notes: [DigitMask], near: Int?) {
        var found: [Candidate] = []
        for c in 0..<81 {
            let bad = BoardRules.clashingNotes(at: c, values: values, notes: notes)
            for d in 1...9 where bad & Mask.bit(d) != 0 { found.append(Candidate(c, d)) }
        }
        guard !found.isEmpty else { return nil }
        func distance(_ x: Candidate) -> Int {
            guard let near else { return 0 }
            return abs(x.cell / 9 - near / 9) + abs(x.cell % 9 - near % 9)
        }
        let pick = found.min { distance($0) < distance($1) }!
        // The house to name: the note cell's row, then column, then box, whichever holds the digit.
        var placed = -1, house = -1
        for h in Geometry.housesOfCell[pick.cell] {
            if let p = Geometry.houses[h].first(where: { Int(values[$0]) == pick.digit }) { placed = p; house = h; break }
        }
        self.notes = found
        note = pick
        self.placed = placed
        self.house = house
    }

    /// Why, for the guide: "Row 1 already has a 5 in r1c3."
    var reason: String {
        let name = Geometry.houseName(house), others = notes.count - 1
        return "\(name.sentenceCase) already has \(Geometry.aDigit(note.digit)) in \(Geometry.cellName(placed))."
            + (others == 0 ? "" : others == 1 ? " 1 other note clashes too." : " \(others) other notes clash too.")
    }

    /// Text for a hint level. There's no technique to name, so `.technique` reads like `.nudge`.
    public func hintText(_ level: HintLevel) -> String {
        let houseName = Geometry.houseName(house)
        switch level {
        case .nudge, .technique:
            return notes.count == 1
                ? "One of your notes breaks a rule. Its row, column or box already has that digit."
                : "Some of your notes break a rule. Their row, column or box already has that digit."
        case .region:
            return "Look at \(houseName). One of its notes is a digit already placed there."
        case .pattern:
            return "Look at the \(note.digit) noted in \(Geometry.cellName(note.cell)). \(houseName.sentenceCase) already has \(Geometry.aDigit(note.digit))."
        case .answer:
            let main = "The \(note.digit) noted in \(Geometry.cellName(note.cell)) can't go there: \(Geometry.cellName(placed)) in \(houseName) already holds \(Geometry.aDigit(note.digit))."
            let others = notes.count - 1
            if others == 0 { return main + " Remove the note." }
            return main + " \(others == 1 ? "1 other note clashes" : "\(others) other notes clash") with a placed digit too. Remove them all."
        }
    }
}

/// Cells whose notes are missing their answer because the player never noted it. The hint
/// narrows from "some cells" to one box, then one cell in it, then the notes that box is missing.
public struct UnfinishedNotes: Sendable, Equatable {
    /// Every cell whose notes lack its answer and never had it.
    public let cells: [Int]
    /// The box the hint narrows to (a house index, 18...26) and the cell in it it points at.
    public let box: Int
    public let cell: Int
    /// The notes to add in that box: for each of its unfinished cells, every digit no placed digit
    /// rules out that the cell has never had (the player's own eliminations stay out).
    public let additions: [Candidate]
    init(cells: [Int], notes: [DigitMask], everNoted: [DigitMask], candidates: [DigitMask], near: Int?) {
        self.cells = cells
        func distance(_ c: Int) -> Int {
            guard let near else { return 0 }
            return abs(c / 9 - near / 9) + abs(c % 9 - near % 9)
        }
        // The selected cell's box when it has one, else the box of the unfinished cell nearest it.
        let nearBox = near.map { Geometry.housesOfCell[$0][2] }
        let inNear = cells.filter { Geometry.housesOfCell[$0][2] == nearBox }
        let pick = (inNear.isEmpty ? cells : inNear).min { distance($0) < distance($1) }!
        let box = Geometry.housesOfCell[pick][2]
        cell = pick
        self.box = box
        additions = cells.filter { Geometry.housesOfCell[$0][2] == box }.flatMap { c in
            let add = candidates[c] & ~notes[c] & ~everNoted[c]
            return (1...9).filter { add & Mask.bit($0) != 0 }.map { Candidate(c, $0) }
        }
    }

    /// Text for a hint level. There's no technique to name, so `.technique` reads like `.nudge`.
    public func hintText(_ level: HintLevel) -> String {
        switch level {
        case .nudge, .technique:
            let some = cells.count == 1 ? "A cell is" : "Some cells are"
            return "\(some) missing notes they need. Note every digit that fits first."
        case .region:
            return "Look at \(Geometry.houseName(box)). A cell in it is missing a note."
        case .pattern:
            return "Look at \(Geometry.cellName(cell)). A digit that fits has no note."
        case .answer:
            let byCell = Dictionary(grouping: additions, by: \.cell)
            let list = byCell.keys.sorted().map { c in
                "\(Geometry.cellName(c)) needs \(Self.list(byCell[c]!.map { String($0.digit) }))"
            }
            return "Box \(box - 17) is missing notes: \(Self.list(list))."
        }
    }

    /// "a", "a and b", "a, b, and c".
    static func list(_ items: [String]) -> String {
        items.count < 3 ? items.joined(separator: " and ") : items.dropLast().joined(separator: ", ") + ", and " + items.last!
    }
}

extension Step {
    /// Text for a given hint level. `instances` is how many places the technique applies
    /// (`Hint.step`); when it's more than one, the nudge and technique levels say so.
    public func hintText(_ level: HintLevel, instances: Int = 1) -> String {
        let tier = difficulty.name.lowercased()
        switch level {
        case .nudge where instances > 1:
            return placements.isEmpty
                ? "There are \(instances) \(tier) moves that remove notes. Find one."
                : "There are \(instances) \(tier) moves that place a digit. Find one."
        case .technique where instances > 1:
            return "Try \(technique.name). There are \(instances). \(technique.summary)"
        case .nudge:
            return GuideMove.nudge(places: !placements.isEmpty, difficulty)
        case .technique:
            return GuideMove.about(technique)
        case .region:
            let hs = houses.isEmpty ? Geometry.sharedHouses(patternCells.array) : houses
            if hs.isEmpty { return "Look around \(Geometry.cellsName(patternCells.array.prefix(3)))." }
            return "Look at \(Array(Set(hs)).sorted().map(Geometry.houseName).joined(separator: ", "))." + ghostNote
        case .pattern:
            return "Look at these cells: \(Geometry.cellsName(patternCells.array))." + ghostNote
        case .answer:
            return explanation
        }
    }

    var ghostNote: String { Highlight.ghostNote(highlights) }
}

extension Highlight {
    /// Explains the dashed ghost notes the board draws for `Role.ghost` highlights.
    static func ghostNote(_ highlights: [Highlight]) -> String {
        let n = highlights.count { $0.role == .ghost }
        if n == 0 { return "" }
        return n == 1 ? " The dashed note is a candidate that's gone from its cell but still counts."
            : " The dashed notes are candidates that are gone from their cells but still count."
    }
}

extension Step {
    /// What's left of this step after the player carried out only part of it: the placements not
    /// yet made and the eliminations still in the notes. Nil unless the player did some of it and
    /// not all. A half-done step can leave the board where its own technique no longer applies
    /// (removing one of a Unique Rectangle's 6s breaks the rectangle), so the next hint would
    /// otherwise be a harder move that makes up for the missing half.
    public func unfinished(values: [UInt8], notes: [DigitMask]) -> Step? {
        let placed = placements.filter { values[$0.cell] == UInt8($0.digit) }
        let toPlace = placements.filter { values[$0.cell] == 0 }
        let removed = eliminations.filter { values[$0.cell] != 0 || (notes[$0.cell] != 0 && notes[$0.cell] & Mask.bit($0.digit) == 0) }
        let toRemove = eliminations.filter { values[$0.cell] == 0 && notes[$0.cell] & Mask.bit($0.digit) != 0 }
        guard !(placed.isEmpty && removed.isEmpty), !(toPlace.isEmpty && toRemove.isEmpty) else { return nil }
        var rest = self
        rest.placements = toPlace
        rest.eliminations = toRemove
        // Pattern notes the player has since removed (the rectangle's own 6 in r1c8) still count:
        // draw them as ghosts, not as notes the cell still has.
        rest.highlights = highlights.map { h in
            var h = h
            if h.digit != 0, values[h.cell] == 0, notes[h.cell] != 0, notes[h.cell] & Mask.bit(h.digit) == 0 { h.role = .ghost }
            return h
        }
        return rest
    }
}
