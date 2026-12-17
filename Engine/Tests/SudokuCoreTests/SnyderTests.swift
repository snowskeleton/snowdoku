import Testing
@testable import SudokuCore

@Suite struct SnyderTests {
    /// Snyder order: box hidden singles first and naked singles last. Full notes: naked singles
    /// first. Both have every strategy, once.
    @Test func twoOrders() {
        let snyder = HumanSolver.allStrategies.map(\.technique)
        let full = HumanSolver.fullNotesStrategies.map(\.technique)
        #expect(Set(snyder) == Set(full) && snyder.count == full.count)
        #expect(snyder.firstIndex(of: .hiddenSingleBox)! < snyder.firstIndex(of: .pairSingleBox)!)
        #expect(snyder.firstIndex(of: .pairSingleLine)! < snyder.firstIndex(of: .nakedSingle)!)
        #expect(full.firstIndex(of: .nakedSingle)! < full.firstIndex(of: .hiddenSingleBox)!)
        #expect(Technique.pairSingleBox.level == .beginner3 && Technique.pairSingleBox.difficulty == .beginner)
        #expect(HumanSolver(method: .fullNotes).strategies.map(\.technique) == full)
    }

    @Test func fullNotesOrderIsSound() {
        var rng = SplitMix64(seed: 99)
        for _ in 0..<60 {
            let (p, s) = Generator.makePuzzle(using: &rng)
            _ = assertSound(p, solution: s, solver: HumanSolver(method: .fullNotes))
        }
    }

    /// A Pair Single is never a plain hidden single: its digit has two or more spots in the house,
    /// and the step shows the marks that rule out all but one.
    @Test func pairSinglesNeedTheirMarks() {
        var rng = SplitMix64(seed: 31)
        var found = 0
        for _ in 0..<80 {
            let (p, s) = Generator.makePuzzle(using: &rng)
            var board = Board(p)
            while !board.isSolved, let step = HumanSolver().nextStep(board) {
                if step.technique == .pairSingleBox || step.technique == .pairSingleLine {
                    found += 1
                    let pl = step.placements[0], h = step.houses[0]
                    #expect(pl.digit == s[pl.cell])
                    #expect(board.positions(pl.digit, h).count >= 2, "\(step.explanation)")
                    #expect(step.highlights.contains { $0.role == .secondary }, "\(step.explanation)")
                    #expect(step.explanation.hasPrefix("Box") || step.explanation.hasPrefix("r"), "\(step.explanation)")
                }
                board.apply(step)
            }
        }
        #expect(found > 30, "found \(found)")
    }

    /// Snyder marks: a digit noted in a box only where it has exactly two spots.
    static func marks(_ b: Board) -> [DigitMask] {
        var notes = [DigitMask](repeating: 0, count: 81)
        for box in 18..<27 {
            for d in 1...9 where b.positionMask(d, box).nonzeroBitCount == 2 {
                for c in b.positions(d, box) { notes[c] |= Mask.bit(d) }
            }
        }
        return notes
    }

    /// With Snyder marks only, Snyder hints don't ask for the missing notes, and never call a cell
    /// with one mark a naked single. Full-notes hints read the same notes as unfinished.
    @Test func snyderHintsReadMarksAsMarks() throws {
        let g = try #require(Grid(classic))
        let sol = try #require(BruteForce.solution(g))
        let board = Board(g)
        let notes = Self.marks(board)
        #expect(notes.contains { $0 != 0 })
        let none = [DigitMask](repeating: 0, count: 81)
        guard case .step(let s, _) = HintEngine.hint(values: g.cells, notes: notes, everNoted: notes, ruledOut: none,
                                                     givens: board.givens, solution: sol, method: .snyder) else {
            Issue.record("expected a step"); return
        }
        #expect(SolvingMethod.snyderToolkit.contains(s.technique))
        if s.technique == .nakedSingle { #expect(board.candidates[s.placements[0].cell].nonzeroBitCount == 1) }
        guard case .unfinishedNotes(let u) = HintEngine.hint(values: g.cells, notes: notes, everNoted: notes,
                                                              givens: board.givens, solution: sol, method: .fullNotes) else {
            Issue.record("expected unfinished notes"); return
        }
        #expect(!u.afterPairs)
    }

    /// Snyder mode, where the next move is outside the Snyder toolkit: the hint asks for full notes
    /// in the box the move needs. Once that's done, it gives the move.
    @Test func asksForFullNotesWhenPairsRunOut() throws {
        var rng = SplitMix64(seed: 5)
        var checked = 0
        let solver = HumanSolver()
        for _ in 0..<60 where checked < 5 {
            let (p, sol) = Generator.makePuzzle(using: &rng)
            var board = Board(p)
            var level = Level.beginner1
            while !board.isSolved, let step = solver.nextStep(board, level: level) {
                level = max(level, step.level)
                guard SolvingMethod.snyderToolkit.contains(step.technique) else {
                    // The player ruled out what the solver eliminated so far, and noted only pairs.
                    let plain = Board(values: board.values, candidates: Board(board.grid).candidates, givens: board.givens)
                    let ruledOut = (0..<81).map { plain.candidates[$0] & ~board.candidates[$0] }
                    let notes = Self.marks(board)
                    let hint = HintEngine.hint(values: board.values, notes: notes, everNoted: notes, ruledOut: ruledOut,
                                               givens: board.givens, solution: sol, solver: solver, method: .snyder, level: level)
                    guard case .unfinishedNotes(let u) = hint else { Issue.record("expected full notes, got \(hint)"); break }
                    #expect(u.afterPairs && Geometry.kind(u.box) == .box && !u.additions.isEmpty)
                    #expect(u.hintText(.nudge).hasPrefix("Pairs won't"))
                    #expect(u.additions.allSatisfy { board.has($0.cell, $0.digit) })
                    // Every candidate noted: now the move itself.
                    let full = board.candidates
                    guard case .step(let s, _) = HintEngine.hint(values: board.values, notes: full, everNoted: full, ruledOut: ruledOut,
                                                                 givens: board.givens, solution: sol, solver: solver, method: .snyder,
                                                                 level: level) else { Issue.record("expected a step"); break }
                    #expect(s.technique == step.technique)
                    checked += 1
                    break
                }
                board.apply(step)
            }
        }
        #expect(checked == 5)
    }

    /// Smart Entry enters a Pair Single once the player has noted its pairs, and not before: the
    /// pairs are pointing (or a hidden pair) that Smart Entry counts once they're noted.
    @Test func smartEntryEntersAPairSingleOnceThePairsAreNoted() {
        var rng = SplitMix64(seed: 77)
        var checked = 0
        for _ in 0..<80 where checked < 20 {
            let (p, _) = Generator.makePuzzle(using: &rng)
            var board = Board(p)
            while !board.isSolved, let step = HumanSolver().nextStep(board) {
                // Only positions reached by placements alone, so the board's candidates are the plain ones.
                guard step.eliminations.isEmpty else { break }
                if step.technique == .pairSingleBox || step.technique == .pairSingleLine {
                    let target = step.placements[0]
                    var notes = [DigitMask](repeating: 0, count: 81)
                    for h in step.highlights where h.role == .secondary { notes[h.cell] |= Mask.bit(h.digit) }
                    let none = [DigitMask](repeating: 0, count: 81)
                    let values = board.values
                    #expect(SmartEntry.isProven(target.digit, at: target.cell, values: values, notes: notes, ruledOut: none, declined: none),
                            "\(step.explanation)")
                    #expect(!SmartEntry.isProven(target.digit, at: target.cell, values: values, notes: none, ruledOut: none, declined: none),
                            "without the pairs noted: \(step.explanation)")
                    checked += 1
                }
                board.apply(step)
            }
        }
        #expect(checked == 20)
    }

    /// A Snyder player who takes every hint, starting with no notes, finishes the puzzle and never
    /// gets the same hint twice in a row: eliminations on cells without notes are kept as marks
    /// (`snyderMarks`), so the hint after them moves on. Applied the way the app does (removed
    /// notes are ruled out; a placed digit clears its peers' copies).
    @Test func takingEverySnyderHintFinishes() {
        var rng = SplitMix64(seed: 404)
        var afterPairs = 0, marked = 0
        for _ in 0..<12 {
            let (p, sol) = Generator.makePuzzle(using: &rng)
            let level = Rater.rate(p, solution: sol).techniqueLevel
            guard level < .impossible else { continue }
            var values = p.cells
            var notes = [DigitMask](repeating: 0, count: 81)
            var ever = notes, ruledOut = notes
            let givens = Board(p).givens
            func add(_ c: Candidate) { notes[c.cell] |= Mask.bit(c.digit); ever[c.cell] |= Mask.bit(c.digit); ruledOut[c.cell] &= ~Mask.bit(c.digit) }
            func remove(_ c: Candidate) {
                guard notes[c.cell] & Mask.bit(c.digit) != 0 else { return }
                notes[c.cell] &= ~Mask.bit(c.digit); ruledOut[c.cell] |= Mask.bit(c.digit)
            }
            var last = ""
            var moves = 0
            while values.contains(0) && moves < 400 {
                moves += 1
                let hint = HintEngine.hint(values: values, notes: notes, everNoted: ever, ruledOut: ruledOut, givens: givens,
                                           solution: sol, method: .snyder, level: level)
                let key = "\(hint)"
                #expect(key != last, "the same hint twice in \(p.string): \(key)")
                if key == last { break }
                last = key
                switch hint {
                case .step(let s, _):
                    let marks = HintEngine.snyderMarks(for: s, values: values, notes: notes, ruledOut: ruledOut)
                    if !marks.isEmpty { marked += 1 }
                    marks.forEach(add)
                    s.eliminations.forEach(remove)
                    for pl in s.placements {
                        values[pl.cell] = UInt8(pl.digit); notes[pl.cell] = 0; ever[pl.cell] = 0
                        for peer in Geometry.peers[pl.cell] { remove(Candidate(peer, pl.digit)) }
                    }
                case .unfinishedNotes(let u):
                    if u.afterPairs { afterPairs += 1 }
                    u.additions.forEach(add)
                case .missingCandidates(let cs):
                    cs.forEach(add)
                default:
                    Issue.record("unexpected hint \(hint)"); moves = 999
                }
            }
            #expect(!values.contains(0), "\(p.string) unfinished after \(moves) hints")
            #expect(values.map(Int.init) == sol.cells.map(Int.init))
        }
        #expect(afterPairs > 0 && marked > 0, "afterPairs \(afterPairs), marked \(marked)")
    }
}
