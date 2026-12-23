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

    /// Full notes read as Snyder marks: 2 and 7 are noted only in r7c8 and r9c8 of box 9, among
    /// other notes. That's a hidden pair the player hasn't found, so it locks nothing. It once did,
    /// and the hint was a 2-String Kite on 8 that called r3c8 and r8c8 the only 8s in column 8
    /// while r7c8 and r9c8 still showed 8. Written as a pair (only 2 and 7 in both), it locks.
    @Test func aPairLocksOnlyOnceWritten() throws {
        // A placed digit, or a cell's notes after "n".
        let cells = """
            n346 n34 n234 5 n269 n2678 n67 1 n6789  n16 8 n12 n679 n269 3 5 4 n679
            5 7 9 n68 4 1 3 n68 2  n23489 n2349 n348 1 7 n256 n246 n569 n456
            n12479 n1249 n14 n36 n2356 n256 8 n569 n14567  n127 6 5 4 8 9 n27 3 n17
            n289 n259 6 n789 n59 4 1 n2578 3  n139 n139 7 2 n139 n568 n46 n568 n4568
            n12348 n12345 n1348 n3678 n1356 n5678 9 n25678 n568
            """.split(whereSeparator: \.isWhitespace)
        try #require(cells.count == 81)
        var values = [UInt8](repeating: 0, count: 81), notes = [DigitMask](repeating: 0, count: 81)
        for (c, s) in cells.enumerated() {
            if s.hasPrefix("n") { for ch in s.dropFirst() { notes[c] |= Mask.bit(ch.wholeNumberValue!) } }
            else { values[c] = UInt8(s)! }
        }
        let sol = try #require(BruteForce.solution(Grid(cells: values)))
        let givens = Board(Grid(cells: values)).givens
        let r7c8 = 61, r9c8 = 79, pair = Mask.bit(2) | Mask.bit(7)

        let read = HintEngine.snyderCandidates(values: values, notes: notes, ruledOut: nil)
        #expect(read[r7c8] & Mask.bit(8) != 0 && read[r9c8] & Mask.bit(8) != 0)
        guard case .step(let s, _) = HintEngine.hint(values: values, notes: notes, everNoted: notes, givens: givens,
                                                     solution: sol, method: .snyder, level: .hard1) else {
            Issue.record("expected a step"); return
        }
        #expect(s.technique != .twoStringKite)

        notes[r7c8] = pair; notes[r9c8] = pair
        let locked = HintEngine.snyderCandidates(values: values, notes: notes, ruledOut: nil)
        #expect(locked[r7c8] == pair && locked[r9c8] == pair)
    }

    /// A cell's list ("38": this cell is a 3 or an 8) whose 8 is noted nowhere else in the box isn't
    /// a box mark. A real mark covers two or three cells; with one spot the player would place it.
    /// It once read as "the box's 8 is here", so the hint called the real 8's cell a missing note.
    @Test func aCellListIsNotABoxMark() throws {
        let g = try #require(Grid(classic))
        let sol = try #require(BruteForce.solution(g))
        let board = Board(g)
        // A cell, and two of its candidates whose answer is elsewhere and which have other spots in its box.
        var found: (cell: Int, d: Int, e: Int)?
        search: for c in board.emptyCells {
            let box = 18 + Geometry.boxOf[c]
            let ds = Mask.digits(board.candidates[c]).filter { $0 != sol[c] && board.positions($0, box).count >= 2 }
            if ds.count >= 2 { found = (c, ds[0], ds[1]); break search }
        }
        let (c, d, e) = try #require(found)
        var notes = [DigitMask](repeating: 0, count: 81)
        notes[c] = Mask.bit(d) | Mask.bit(e)
        let read = HintEngine.snyderCandidates(values: g.cells, notes: notes, ruledOut: nil)
        for other in board.positions(d, 18 + Geometry.boxOf[c]) { #expect(read[other] & Mask.bit(d) != 0) }
        #expect(HintEngine.snyderMissing(values: g.cells, notes: notes, ruledOut: nil, solution: sol).isEmpty)
        let hint = HintEngine.hint(values: g.cells, notes: notes, everNoted: notes, ruledOut: nil,
                                   givens: board.givens, solution: sol, method: .snyder)
        if case .missingCandidates(let m) = hint { Issue.record("asked for missing notes \(m)") }
        // What's left of a mark is still one: with d crossed out of another cell of the box, the
        // lone d says the box's d is here.
        let box = Geometry.houses[18 + Geometry.boxOf[c]]
        let other = try #require(board.positions(d, 18 + Geometry.boxOf[c]).first { $0 != c })
        var ruledOut = [DigitMask](repeating: 0, count: 81)
        ruledOut[other] = Mask.bit(d)
        let remnant = HintEngine.snyderCandidates(values: g.cells, notes: notes, ruledOut: ruledOut)
        #expect(box.allSatisfy { $0 == c || remnant[$0] & Mask.bit(d) == 0 })
    }

    /// Snyder mode, where the next move is outside the Snyder toolkit: the hint asks for full notes
    /// in the box the move needs. Once that's done, it gives the move.
    /// A Pair Single where the player already noted the digit's spots is Pointing on their board:
    /// the hint names the note to cross out, not the placement.
    @Test func pairSingleOverNotedSpotsIsPointing() throws {
        var rng = SplitMix64(seed: 9)
        var checked = 0
        let solver = HumanSolver()
        for _ in 0..<40 where checked < 5 {
            let (p, sol) = Generator.makePuzzle(using: &rng)
            var board = Board(p)
            var level = Level.beginner1
            while !board.isSolved, let step = solver.nextStep(board, level: level) {
                level = max(level, step.level)
                if step.technique == .pairSingleBox || step.technique == .pairSingleLine {
                    let full = board.candidates
                    guard case .step(let s, _) = HintEngine.hint(values: board.values, notes: full, everNoted: full,
                                                                 givens: board.givens, solution: sol, solver: solver,
                                                                 method: .snyder, level: level) else { Issue.record("expected a step"); break }
                    #expect(s.technique != .pairSingleBox && s.technique != .pairSingleLine)
                    checked += 1
                    break
                }
                board.apply(step)
            }
        }
        #expect(checked == 5)
    }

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

    /// A Snyder hint for a move seen from notes the player hasn't written (a hidden subset's digits,
    /// Pointing's marks, a Pair Single's blocking marks) asks for those notes at the pattern level,
    /// and stops asking once they're written. Full notes never ask.
    @Test func hintsAskForTheNotesTheMoveNeeds() throws {
        var rng = SplitMix64(seed: 12)
        var seen: Set<Technique> = []
        let none = [DigitMask](repeating: 0, count: 81)
        for _ in 0..<80 where seen.count < 4 {
            let (p, sol) = Generator.makePuzzle(using: &rng)
            let level = Rater.rate(p, solution: sol).techniqueLevel
            var board = Board(p)
            while !board.isSolved, let step = HumanSolver().nextStep(board, level: level) {
                // Only positions reached by placements, so no notes is an honest Snyder board.
                guard step.eliminations.isEmpty || [.hiddenPair, .hiddenTriple, .pointing].contains(step.technique) else { break }
                let hint = HintEngine.hint(values: board.values, notes: none, everNoted: none, ruledOut: none,
                                           givens: board.givens, solution: sol, method: .snyder, level: level)
                if case .step(let s, _) = hint, !s.notesToWrite.isEmpty {
                    seen.insert(s.technique)
                    #expect(s.hintText(.pattern).hasPrefix("Note the "), "\(s.hintText(.pattern))")
                    #expect(s.hintText(.region).contains("haven't noted"))
                    #expect(s.notesToWrite.allSatisfy { board.has($0.cell, $0.digit) })
                    var notes = none
                    for c in s.notesToWrite { notes[c.cell] |= Mask.bit(c.digit) }
                    if case .step(let again, _) = HintEngine.hint(values: board.values, notes: notes, everNoted: notes, ruledOut: none,
                                                                   givens: board.givens, solution: sol, method: .snyder, level: level) {
                        #expect(again.notesToWrite.isEmpty || again.technique != s.technique || again.patternCells != s.patternCells,
                                "\(again.hintText(.pattern))")
                    }
                    if case .step(let full, _) = HintEngine.hint(values: board.values, notes: board.candidates, everNoted: board.candidates,
                                                                  givens: board.givens, solution: sol, method: .fullNotes, level: level) {
                        #expect(full.notesToWrite.isEmpty)
                    }
                }
                if !step.eliminations.isEmpty { break }
                board.apply(step)
            }
        }
        #expect(seen.contains(.pairSingleBox) || seen.contains(.pairSingleLine), "\(seen)")
        #expect(seen.count >= 2, "\(seen)")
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
