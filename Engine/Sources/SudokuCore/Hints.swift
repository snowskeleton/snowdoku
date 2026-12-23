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
    /// The next step, and how many distinct instances of its technique the position has
    /// (1 for chains and forcing, which aren't searched exhaustively).
    case step(Step, instances: Int)
}

public enum HintEngine {
    /// Produces a hint for the player's current state.
    /// - Parameters:
    ///   - values: the player's entered digits (0 = empty), including givens.
    ///   - notes: the player's pencil marks, or nil to use computed candidates.
    ///   - everNoted: every note each cell has had since it last held a digit, so a missing answer
    ///     the player never noted (unfinished notes) isn't mistaken for one they removed. Nil
    ///     counts every missing answer as removed.
    ///   - ruledOut: the notes the player took out of each cell (`Journal.ruledOut`). Snyder mode
    ///     reads these, not the notes, as the player's eliminations.
    ///   - method: how the player solves. With full notes, the player's notes are their candidates,
    ///     and a cell missing its answer means unfinished notes. With Snyder, notes are read as box
    ///     marks (`snyderCandidates`): a note never written is only not looked at yet, and only a
    ///     move outside the Snyder toolkit asks for full notes, in the box it needs.
    ///   - level: the puzzle's level (`Rating.techniqueLevel`): the hint is the move the solver
    ///     would make with that level's techniques, in its solve order, and goes beyond the level
    ///     only if nothing within it applies (the player's own notes can make that happen).
    ///   - near: the selected cell, if any: when the next technique applies in several places,
    ///     the hint shows the one closest to it.
    public static func hint(values: [UInt8], notes: [DigitMask]?, everNoted: [DigitMask]? = nil, ruledOut: [DigitMask]? = nil,
                            givens: CellSet, solution: Grid, solver: HumanSolver = HumanSolver(), method: SolvingMethod = .fullNotes,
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
            switch method {
            case .fullNotes:
                if !missing.isEmpty, let everNoted {
                    return .unfinishedNotes(UnfinishedNotes(cells: missing, notes: notes, everNoted: everNoted,
                                                            candidates: board.candidates, near: near))
                }
                // Respect the player's eliminations: intersect computed candidates with their notes.
                let merged = (0..<81).map { notes[$0] == 0 ? board.candidates[$0] : board.candidates[$0] & notes[$0] }
                board = Board(values: values, candidates: merged, givens: givens)
            case .snyder:
                // A box's marks that leave out where its copy really goes: that note is needed.
                let unmarked = snyderMissing(values: values, notes: notes, ruledOut: ruledOut, solution: solution)
                if !unmarked.isEmpty { return .missingCandidates(unmarked) }
                let read = snyderCandidates(values: values, notes: notes, ruledOut: ruledOut)
                // Never an answer: a removed one was caught above.
                let kept = (0..<81).map { c in read[c] | (board.candidates[c] & Mask.bit(solution[c])) }
                board = Board(values: values, candidates: kept, givens: givens)
            }
        }
        var solver = solver
        if var s = solver.nextStep(board, level: level) {
            // A Pair Single in a house where the player already noted the digit: their notes show
            // its spots, so the move is crossing one out (Pointing), then a plain hidden single.
            if let notes, Self.notesShowSpots(of: s, notes) {
                let rest = HumanSolver(strategies: solver.strategies.filter { ![.pairSingleBox, .pairSingleLine].contains($0.technique) })
                if let other = rest.nextStep(board, level: level) { s = other; solver = rest }
            }
            if method == .snyder, let notes, !SolvingMethod.snyderToolkit.contains(s.technique),
               let full = UnfinishedNotes(needing: s, notes: notes, candidates: board.candidates) {
                return .unfinishedNotes(full)
            }
            let hint = instances(of: s, board, solver: solver, near: near)
            if method == .snyder, let notes, case .step(var step, let n) = hint {
                step.notesToWrite = Self.notesToWrite(for: step, values: values, notes: notes)
                return .step(step, instances: n)
            }
            return hint
        }
        let c = board.emptyCells.min { board.candidates[$0].nonzeroBitCount < board.candidates[$1].nonzeroBitCount }!
        return .step(Step(.bruteForce, placements: [Candidate(c, solution[c])], houses: Geometry.housesOfCell[c],
                          highlights: [Highlight(c, solution[c], .pattern)],
                          explanation: "No technique works here. \(Geometry.cellName(c)) is \(solution[c])."), instances: 1)
    }

    /// The notes a Snyder player needs to see `step` and hasn't written (`Step.notesToWrite`). A
    /// hidden subset is seen from its digits' spots, Pointing from its digit's marks, and a Pair
    /// Single from the marks that block its house. Claiming is seen along its line, not from notes.
    static func notesToWrite(for step: Step, values: [UInt8], notes: [DigitMask]) -> [Candidate] {
        let role: Highlight.Role
        switch step.technique {
        case .hiddenPair, .hiddenTriple, .pointing: role = .pattern
        case .pairSingleBox, .pairSingleLine: role = .secondary
        default: return []
        }
        var out: [Candidate] = []
        for h in step.highlights where h.role == role && h.digit != 0 && values[h.cell] == 0
            && notes[h.cell] & Mask.bit(h.digit) == 0 {
            let c = Candidate(h.cell, h.digit)
            if !out.contains(c) { out.append(c) }
        }
        return out
    }

    /// Whether `s` is a Pair Single whose house already has its digit noted outside the target.
    static func notesShowSpots(of s: Step, _ notes: [DigitMask]) -> Bool {
        guard s.technique == .pairSingleBox || s.technique == .pairSingleLine,
              let p = s.placements.first, let h = s.houses.first else { return false }
        return Geometry.houses[h].contains { $0 != p.cell && notes[$0] & Mask.bit(p.digit) != 0 }
    }

    /// The candidates a Snyder player's notes say, read as box marks and written subsets.
    ///
    /// - **Box marks.** A digit noted in some cells of a box means the box's copy is in one of
    ///   them: it's out of the box's other cells.
    /// - **Written subsets** (`notedSubsets`). Two or three cells of a house whose notes, together,
    ///   are exactly two or three digits noted nowhere else in the house: those cells hold those
    ///   digits, no other digit goes there, and in a row or column the digits leave its other
    ///   cells. A box's two digits marked on the same two cells are one. So is a hidden pair a
    ///   player found in a row across two boxes and wrote in, "45" in both cells; its notes aren't
    ///   box marks (`markNotes`), or the 4 would read as box 8's only spot for a 4. A subset only
    ///   counts once the player has written it, so the hint never leans on one they haven't found
    ///   and explains itself with notes their board still has.
    ///
    /// A digit with no note in a box is open wherever the board allows. On top of the board's
    /// candidates, less what the player took out (`ruledOut`).
    public static func snyderCandidates(values: [UInt8], notes: [DigitMask], ruledOut: [DigitMask]?) -> [DigitMask] {
        var cand = Board(Grid(cells: values)).candidates
        if let ruledOut { for c in 0..<81 { cand[c] &= ~ruledOut[c] } }
        let subsets = notedSubsets(values: values, notes: notes)
        let marks = markNotes(values: values, notes: notes, subsets: subsets, ruledOut: ruledOut)
        for h in 18..<27 {
            let cells = Geometry.houses[h].filter { values[$0] == 0 }
            for d in 1...9 {
                let bit = Mask.bit(d)
                let noted = cells.filter { marks[$0] & bit != 0 }
                guard !noted.isEmpty else { continue }
                for c in cells where !noted.contains(c) { cand[c] &= ~bit }
            }
        }
        for sub in subsets {
            for c in Geometry.houses[sub.house] where values[c] == 0 {
                cand[c] &= sub.cells.contains(c) ? sub.digits : ~sub.digits
            }
        }
        return cand
    }

    /// A subset the player wrote in a house: `cells` (two or three) whose notes, together, are
    /// exactly `digits`, which no other cell of the house has noted. In a row or column the cells
    /// span two boxes or more (in one box they'd read as that box's marks), and no other cell of
    /// those boxes has the digits noted (else they're box marks that happen to line up).
    public struct NotedSubset: Sendable, Equatable {
        public let house: Int
        public let cells: [Int]
        public let digits: DigitMask
    }

    /// Every subset of two or three cells written in the player's notes (see `NotedSubset`).
    public static func notedSubsets(values: [UInt8], notes: [DigitMask]) -> [NotedSubset] {
        var out: [NotedSubset] = []
        // Boxes first: a line's subset may lean on a box's.
        for h in Array(18..<27) + Array(0..<18) {
            let noted = Geometry.houses[h].filter { values[$0] == 0 && notes[$0] != 0 }
            for size in 2...3 where noted.count >= size {
                let pool = noted.filter { notes[$0].nonzeroBitCount <= size }
                guard pool.count >= size else { continue }
                _ = forEachCombination(pool.count, size) { idx in
                    let cells = idx.map { pool[$0] }
                    let u = cells.reduce(DigitMask(0)) { $0 | notes[$1] }
                    guard u.nonzeroBitCount == size,
                          !noted.contains(where: { !cells.contains($0) && notes[$0] & u != 0 }) else { return true }
                    if h < 18 {
                        // Across boxes, and not box marks lining up by chance: in each box it
                        // touches, its digits are noted only in its own cells, or its cells there
                        // are locked to its digits by a subset written in that box (the box was
                        // noted in full after the line's subset was written).
                        let boxes = Set(cells.map { Geometry.boxOf[$0] })
                        let boxSubsets = out.filter { $0.house >= 18 && $0.digits == u && $0.cells.allSatisfy { notes[$0] == u } }
                        guard boxes.count > 1, boxes.allSatisfy({ b in
                            Geometry.houses[18 + b].allSatisfy { c in cells.contains(c) || values[c] != 0 || notes[c] & u == 0 }
                                || boxSubsets.contains { $0.house == 18 + b && cells.filter { Geometry.boxOf[$0] == b }.allSatisfy($0.cells.contains) }
                        }) else { return true }
                    }
                    out.append(NotedSubset(house: h, cells: cells, digits: u))
                    return true
                }
            }
        }
        return out
    }

    /// The notes that are box marks: all of them, except those of subsets written in a row or
    /// column (those say where the line's copies go, not the box's), and cell lists. A digit noted
    /// in only one cell of its box, beside other notes there, is that cell's list ("38": this cell
    /// is a 3 or an 8), not the box's mark: a real mark covers two or three cells, and a digit with
    /// one spot gets placed. It is still a mark when it's what's left of one: the player crossed
    /// the digit out of another cell of the box (`ruledOut`), unless the cell has a second lone
    /// note (two digits can't both have only that cell). A lone note on its own stays a mark
    /// (`snyderMarks` writes one when a move leaves one spot).
    static func markNotes(values: [UInt8], notes: [DigitMask], subsets: [NotedSubset], ruledOut: [DigitMask]?) -> [DigitMask] {
        var inLine = [DigitMask](repeating: 0, count: 81)
        for sub in subsets where sub.house < 18 { for c in sub.cells { inLine[c] |= sub.digits } }
        var marks = notes
        var lone = [DigitMask](repeating: 0, count: 81), remnant = lone
        for h in 18..<27 {
            for d in 1...9 {
                let bit = Mask.bit(d)
                let noted = Geometry.houses[h].filter { values[$0] == 0 && notes[$0] & bit != 0 }
                if !noted.isEmpty && noted.allSatisfy({ inLine[$0] & bit != 0 }) {
                    for c in noted { marks[c] &= ~bit }
                } else if noted.count == 1, notes[noted[0]] != bit {
                    lone[noted[0]] |= bit
                    if Geometry.houses[h].contains(where: { $0 != noted[0] && values[$0] == 0 && (ruledOut?[$0] ?? 0) & bit != 0 }) {
                        remnant[noted[0]] |= bit
                    }
                }
            }
        }
        for c in 0..<81 where lone[c] != 0 {
            let list = lone[c].nonzeroBitCount > 1 ? lone[c] : lone[c] & ~remnant[c]
            marks[c] &= ~list
        }
        return marks
    }

    /// Snyder marks that leave out the cell where their digit really goes in the box, and written
    /// subsets with a cell whose notes leave out its answer.
    static func snyderMissing(values: [UInt8], notes: [DigitMask], ruledOut: [DigitMask]?, solution: Grid) -> [Candidate] {
        let subsets = notedSubsets(values: values, notes: notes)
        let marks = markNotes(values: values, notes: notes, subsets: subsets, ruledOut: ruledOut)
        var missing: [Candidate] = []
        for h in 18..<27 {
            for d in 1...9 {
                let bit = Mask.bit(d)
                let cells = Geometry.houses[h].filter { values[$0] == 0 }
                guard cells.contains(where: { marks[$0] & bit != 0 }),
                      let answer = cells.first(where: { solution[$0] == d }), notes[answer] & bit == 0 else { continue }
                missing.append(Candidate(answer, d))
            }
        }
        for sub in subsets {
            for c in sub.cells where notes[c] & Mask.bit(solution[c]) == 0 {
                let x = Candidate(c, solution[c])
                if !missing.contains(x) { missing.append(x) }
            }
        }
        return missing
    }

    /// What applying `step` writes, for a Snyder player: an elimination on a cell where the digit
    /// isn't noted can't be removed, so it's kept the Snyder way, as marks: the digit is noted in
    /// every spot it has left in that box. (Read back as marks, `snyderCandidates`, they rule the
    /// eliminated cells out.) Notes already there stay; the eliminations of noted digits are
    /// removed as usual. A hidden subset is written as itself instead: its digits, in its cells,
    /// which read back as a written subset (`notedSubsets`).
    public static func snyderMarks(for step: Step, values: [UInt8], notes: [DigitMask], ruledOut: [DigitMask]?) -> [Candidate] {
        if [.hiddenPair, .hiddenTriple, .hiddenQuad].contains(step.technique) {
            return step.highlights.filter { $0.role == .pattern && notes[$0.cell] & Mask.bit($0.digit) == 0 }
                .map { Candidate($0.cell, $0.digit) }
        }
        let read = snyderCandidates(values: values, notes: notes, ruledOut: ruledOut)
        let unnoted = step.eliminations.filter { notes[$0.cell] & Mask.bit($0.digit) == 0 }
        var add: [Candidate] = []
        var done = Set<[Int]>()
        for e in unnoted {
            let box = 18 + Geometry.boxOf[e.cell]
            guard done.insert([box, e.digit]).inserted else { continue }
            let gone = Set(step.eliminations.filter { $0.digit == e.digit }.map(\.cell))
            for c in Geometry.houses[box] where values[c] == 0 && read[c] & Mask.bit(e.digit) != 0 && !gone.contains(c)
                && notes[c] & Mask.bit(e.digit) == 0 {
                add.append(Candidate(c, e.digit))
            }
        }
        return add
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
        return "\(name.sentenceCase) already has a \(note.digit) in \(Geometry.cellName(placed))."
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
            return "Look at the \(note.digit) noted in \(Geometry.cellName(note.cell)). \(houseName.sentenceCase) already has a \(note.digit)."
        case .answer:
            let main = "The \(note.digit) noted in \(Geometry.cellName(note.cell)) can't go there: \(Geometry.cellName(placed)) in \(houseName) already holds a \(note.digit)."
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
    /// Snyder mode: the box marks have run out, and the next move needs full notes in this box.
    public let afterPairs: Bool

    init(cells: [Int], notes: [DigitMask], everNoted: [DigitMask], candidates: [DigitMask], near: Int?) {
        afterPairs = false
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

    /// Snyder mode's switch to full notes: the next move is `step`, outside the Snyder toolkit, and
    /// some cell of its pattern isn't noted in full. Points at the box, of those the move needs,
    /// with the fewest candidates to add (then the most of the move's cells, then the one nearest
    /// the top left), and adds every candidate missing there. A nearly full box is quick to note
    /// in full, and its lists show subsets at a glance. Nil when every cell the step needs is
    /// already noted in full.
    init?(needing step: Step, notes: [DigitMask], candidates: [DigitMask]) {
        // The pattern's cells, not the targets: a note never written needs no removing.
        let involved = Set(step.highlights.filter { $0.digit != 0 }.map(\.cell))
        let short = involved.filter { candidates[$0] & ~notes[$0] != 0 }.sorted()
        guard !short.isEmpty else { return nil }
        let byBox = Dictionary(grouping: short) { Geometry.boxOf[$0] }
        func toAdd(_ b: Int) -> Int {
            Geometry.houses[18 + b].reduce(0) { $0 + (candidates[$1] & ~notes[$1]).nonzeroBitCount }
        }
        let box = byBox.keys.min { (toAdd($0), -byBox[$0]!.count, $0) < (toAdd($1), -byBox[$1]!.count, $1) }!
        afterPairs = true
        self.box = 18 + box
        cells = Geometry.houses[18 + box].filter { candidates[$0] & ~notes[$0] != 0 }
        cell = byBox[box]!.first!
        additions = cells.flatMap { c in (1...9).filter { candidates[c] & ~notes[c] & Mask.bit($0) != 0 }.map { Candidate(c, $0) } }
    }

    /// Text for a hint level. There's no technique to name, so `.technique` reads like `.nudge`.
    public func hintText(_ level: HintLevel) -> String {
        if afterPairs { return afterPairsText(level) }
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

    private func afterPairsText(_ level: HintLevel) -> String {
        switch level {
        case .nudge, .technique:
            return "Pairs won't get further here. It's time to note every digit that fits."
        case .region:
            return "Note every digit that fits in \(Geometry.houseName(box))."
        case .pattern:
            return "Start with \(Geometry.cellName(cell)). It needs all its notes."
        case .answer:
            let byCell = Dictionary(grouping: additions, by: \.cell)
            let list = byCell.keys.sorted().map { c in
                "\(Geometry.cellName(c)) needs \(Self.list(byCell[c]!.map { String($0.digit) }))"
            }
            return "Box \(box - 17) needs full notes: \(Self.list(list))."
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
        let tier = difficulty.name.lowercased(), aTier = difficulty.article
        switch level {
        case .nudge where instances > 1:
            return placements.isEmpty
                ? "There are \(instances) \(tier) moves that remove notes. Find one."
                : "There are \(instances) \(tier) moves that place a digit. Find one."
        case .technique where instances > 1:
            return "Try \(technique.name). There are \(instances). \(technique.summary)"
        case .nudge:
            return placements.isEmpty
                ? "You can remove a note. Look for \(aTier) move."
                : "You can place a digit. Look for \(aTier) move."
        case .technique:
            return "Try \(technique.name). \(technique.summary)"
        case .region:
            let hs = houses.isEmpty ? Geometry.sharedHouses(patternCells.array) : houses
            if hs.isEmpty { return "Look around \(Geometry.cellsName(patternCells.array.prefix(3)))." }
            let unwritten = notesToWrite.isEmpty ? "" : " It needs candidates you haven't noted."
            return "Look at \(Array(Set(hs)).sorted().map(Geometry.houseName).joined(separator: ", "))." + unwritten + ghostNote
        case .pattern:
            if notesToWrite.isEmpty { return "Look at these cells: \(Geometry.cellsName(patternCells.array))." + ghostNote }
            let rest = patternCells.array.filter { c in !notesToWrite.contains { $0.cell == c } }
            return notesToWriteText + (rest.isEmpty ? "" : " Then look at \(UnfinishedNotes.list(rest.map(Geometry.cellName))).") + ghostNote
        case .answer:
            return explanation
        }
    }

    /// Asks for `notesToWrite`, digits with the same cells together: "Note the 1 in r1c4 and r1c5,
    /// and the 6 and 7 in r1c4, r1c5, and r2c4."
    var notesToWriteText: String {
        if notesToWrite.isEmpty { return "" }
        var groups: [(cells: [Int], digits: [Int])] = []
        for d in Array(Set(notesToWrite.map(\.digit))).sorted() {
            let cells = notesToWrite.filter { $0.digit == d }.map(\.cell).sorted()
            if let i = groups.firstIndex(where: { $0.cells == cells }) { groups[i].digits.append(d) }
            else { groups.append((cells, [d])) }
        }
        let parts = groups.map { g in
            "the \(UnfinishedNotes.list(g.digits.map(String.init))) in \(UnfinishedNotes.list(g.cells.map(Geometry.cellName)))"
        }
        return "Note \(UnfinishedNotes.list(parts))."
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
