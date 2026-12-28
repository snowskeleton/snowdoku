import Foundation
import Testing
@testable import SudokuCore

/// The guided solve (`GuidedSolve`): a player who does exactly what the guide shows, with the
/// gestures it shows, solves the puzzle without a wrong digit or a wrong note.
@Suite struct GuidedSolveTests {
    /// A player following the guide: each move's gestures go through `BoardRules`, as a game's
    /// taps and drags do, and a drag changes every cell its line crosses, not just the ones aimed at.
    struct Player {
        var journal: Journal
        let solution: Grid
        let givens: CellSet
        var guide = GuidedSolve()
        let settings = BoardRules.Settings(smartEntry: false)

        init(_ puzzle: Grid, solution: Grid) {
            journal = Journal(values: puzzle.cells)
            self.solution = solution
            givens = CellSet((0..<81).filter { puzzle[$0] != 0 })
        }

        var reading: BoardReading { BoardReading(values: journal.values, notes: journal.notes, ruledOut: journal.ruledOut) }

        mutating func next(level: Level = .beginner1) -> GuideMove? {
            guide.next(journal, givens: givens, solution: solution, level: level)
        }

        /// `asked`: notes a move asked to take out, so even one just written counts as ruled out.
        mutating func run(_ command: Command, asked: [Candidate] = []) {
            switch BoardRules.resolve(command, in: journal, settings: settings, justNoted: journal.justNoted.subtracting(asked)) {
            case let .apply(resolved, changes): journal.append(Action(source: .player, command: resolved, changes: changes), at: 0)
            case .undo: journal.undo(at: 0)
            case .nothing, .refuse: break
            }
        }

        /// Carries out `m`'s next digit with its gestures. Returns the cells whose notes or digit changed.
        @discardableResult
        mutating func perform(_ m: GuideMove) -> Set<Int> {
            let before = journal.board, asked = m.kind == .removeNotes ? m.items : []
            let gestures = GuidedSolve.gestures(m, values: journal.values, notes: journal.notes, skipsClashes: settings.skipClashingNotes)
            for g in gestures {
                switch m.kind {
                case .place, .clear:
                    run(.place(digit: m.digit, cell: g[0]))
                case .addNotes, .removeNotes:
                    if g.count == 1 {
                        run(.toggleNote(digit: m.digit, cell: g[0], kind: .grid, confirms: false), asked: asked)
                    } else {
                        var cells: [Int] = []
                        for (a, b) in zip(g, g.dropFirst()) {
                            for c in GuidedSolve.crossed(a, b).sorted() where !cells.contains(c) { cells.append(c) }
                        }
                        let adding = journal.notes[g[0]] & Mask.bit(m.digit) == 0
                        run(.setNote(digit: m.digit, cells: cells, adding: adding, kind: .grid), asked: asked)
                    }
                }
            }
            return Set((0..<81).filter { journal.cell($0) != before[$0] })
        }
    }

    static func bank() throws -> [BankedPuzzle] {
        let url = URL(filePath: #filePath).deletingLastPathComponent()
            .appending(path: "../../../App/Resources/Puzzles.tsv").standardized
        return BankedPuzzle.parse(try String(contentsOf: url, encoding: .utf8))
    }

    /// Two puzzles of each level up to `last`, so every kind of move gets used.
    static func sample(upTo last: Level = .expert4) throws -> [BankedPuzzle] {
        let bank = try bank()
        return Level.allCases.filter { $0 <= last }.flatMap { l in bank.filter { $0.level == l }.prefix(2) }
    }

    @Test func followingTheGuideSolves() throws {
        let puzzles = try Self.sample()
        #expect(puzzles.count >= 30)
        let failures = Mutexed<[String]>([])
        let seen = Mutexed<Set<String>>([])
        // Four workers at most: the machine is in use during the day.
        DispatchQueue.concurrentPerform(iterations: 4) { w in for i in stride(from: w, to: puzzles.count, by: 4) {
            let b = puzzles[i]
            let solution = BruteForce.solution(b.puzzle)!
            var p = Player(b.puzzle, solution: solution)
            var moves = 0
            func fail(_ s: String) { failures.with { $0.append("\(b.puzzle.string) [\(b.level.name)] move \(moves): \(s)") } }
            while let m = p.next(level: b.rating.techniqueLevel) {
                moves += 1
                seen.with { _ = $0.insert(m.title) }
                guard moves < 2000 else { fail("no end"); break }
                // A player who follows the guide never needs fixing.
                if m.isFix { fail("fix: \(m.text)"); break }
                if m.kind == .place && solution[m.cells[0]] != m.digit { fail("wrong digit \(m.digit) at \(m.cells[0])"); break }
                if m.kind == .removeNotes, let c = m.cells.first(where: { solution[$0] == m.digit }) {
                    fail("removes the answer \(m.digit) at \(c): \(m.text)"); break
                }
                // Each gesture changes only the cells the move is about (and a placement's peers).
                let changed = p.perform(m)
                if changed.isEmpty { fail("did nothing: \(m.kind) \(m.digit) \(m.cells) \(m.text)"); break }
                if m.isNotes, !changed.isSubset(of: Set(m.cells)) {
                    fail("drag changed \(changed.subtracting(m.cells).sorted()) too: \(m.kind) \(m.digit) \(m.cells)"); break
                }
            }
            if p.journal.values != solution.cells { fail("stopped unsolved") }
        } }
        let bad = failures.with { $0 }
        #expect(bad.isEmpty, "\(bad.count) failed: \(bad.prefix(5).joined(separator: "\n"))")
        let titles = seen.with { $0 }
        for s in ["Single", "Pair", "Pointing", "Hidden Pair", "Naked Single", "X-Wing"] { #expect(titles.contains(s), "never saw \(s)") }
    }

    /// A move found by scanning for one digit (a single, or its pairs and what they rule out).
    static func scans(_ m: GuideMove) -> Bool { ["Single", "Pair", "Three in line", "Three on a pair", "Pointing", "Claiming"].contains(m.title) }

    /// One digit at a time: the guide moves to another digit only once the one before has nothing
    /// to do, and it starts with the most placed digit.
    @Test func oneDigitAtATime() throws {
        let known = Set(Technique.allCases)
        for b in try Self.sample().filter({ $0.level <= .medium2 }) {
            var p = Player(b.puzzle, solution: BruteForce.solution(b.puzzle)!)
            let counts = (0...9).map { d in b.puzzle.cells.count { $0 == d } }
            var last = (1...9).max { (counts[$0], -$0) < (counts[$1], -$1) }!
            while let m = p.next(level: b.rating.techniqueLevel), Self.scans(m) {
                #expect(m.digit == last || GuidedSolve.scan(last, p.reading, known, near: nil) == nil, "left \(last) for \(m.digit) with work to do")
                last = m.digit
                p.perform(m)
            }
        }
    }

    /// Each ray starts at its cause (a placed copy of the digit, or cells noting it), runs along its
    /// row or column, and crosses only empty cells. A single's rays cross every other cell in its house.
    @Test func raysPointFromTheirCause() throws {
        for b in try Self.sample().filter({ $0.level <= .hard1 }) {
            var p = Player(b.puzzle, solution: BruteForce.solution(b.puzzle)!)
            var moves = 0
            while let m = p.next(level: b.rating.techniqueLevel), moves < 400 {
                moves += 1
                let values = p.journal.values, notes = p.journal.notes
                for r in m.rays {
                    #expect(!r.crossed.isEmpty)
                    if r.from.isEmpty {
                        // The player's own eliminations.
                        #expect(r.line == nil && r.notes.isEmpty && r.crossed.allSatisfy { p.journal.ruledOut[$0] != 0 }, "\(m.text): \(r)")
                        continue
                    }
                    let placed = r.from.count == 1 && values[r.from[0]] != 0
                    #expect(Set(r.notes.map(\.cell)) == (placed ? [] : Set(r.from)), "\(m.text): \(r)")
                    if !placed {
                        // Marks or a lock: noted cells in one box, or a subset written in one row or column.
                        #expect(r.notes.allSatisfy { notes[$0.cell] & Mask.bit($0.digit) != 0 }, "\(m.text): draws a note that isn't there: \(r)")
                        #expect(!Geometry.sharedHouses(r.from).isEmpty, "\(m.text): \(r)")
                        // The cells the words name, all of them.
                        let told = m.text.components(separatedBy: ". ").contains { s in r.from == (0..<81).filter { s.contains(Geometry.cellName($0)) } }
                        #expect(told, "\(m.text): draws \(r.from.map(Geometry.cellName))")
                    }
                    #expect(r.crossed.allSatisfy { values[$0] == 0 }, "\(m.text): \(r)")
                    if let line = r.line {
                        #expect(line < 18)
                        #expect((r.from + r.crossed).allSatisfy { Geometry.houseSets[line].contains($0) }, "\(m.text): \(r)")
                    } else if placed {
                        #expect(r.crossed.allSatisfy { Geometry.boxOf[$0] == Geometry.boxOf[r.from[0]] }, "\(m.text): \(r)")
                    }
                }
                if m.title == "Single", let h = m.houses.first {
                    let others = Set(Geometry.houses[h].filter { values[$0] == 0 && $0 != m.cells[0] })
                    let miss = others.subtracting(m.rays.flatMap(\.crossed))
                    #expect(miss.isEmpty, "\(m.text) leaves out \(miss.map(Geometry.cellName))")
                    #expect(m.rays.allSatisfy { $0.from.count != 1 || values[$0.from[0]] == UInt8(m.digit) }, "\(m.text): \(m.rays)")
                }
                p.perform(m)
            }
        }
    }

    /// A move that says what its cells can hold, or where digits fit, proves it: every digit or spot it rules
    /// out has a line from what does, and the words give each reason the board doesn't show by itself.
    @Test func claimsAreProven() throws {
        var holds = 0, fits = 0, crossedOut = 0
        for b in try Self.sample(upTo: .master3) {
            var p = Player(b.puzzle, solution: BruteForce.solution(b.puzzle)!)
            while let m = p.next(level: b.rating.techniqueLevel) {
                let read = p.reading, claim = m.text.components(separatedBy: ". ")[0]
                let cells = (0..<81).filter { claim.contains(Geometry.cellName($0)) }
                p.perform(m)
                // Half done, it keeps the words of the board it started on.
                guard !m.isPartDone else { continue }
                var out: [Candidate] = []
                if m.technique == .nakedSingle || claim.contains(" can hold only ") {
                    holds += 1
                    #expect(m.lookAt == cells, "\(m.text): looks at \(m.lookAt.map(Geometry.cellName))")
                    out = cells.flatMap { c in (1...9).filter { read.candidates[c] & Mask.bit($0) == 0 }.map { Candidate(c, $0) } }
                    // Digits that aren't placed around the cells are named, and so is a note crossed out.
                    let unplaced = out.filter { if case .placed? = read.reason($0) { false } else { true } }
                    let except = Set(unplaced.map(\.digit)).filter { d in !cells.contains { read.candidates[$0] & Mask.bit(d) != 0 } }.sorted().map(String.init)
                    let have = "every other digit" + (except.isEmpty ? "." : " except \(UnfinishedNotes.list(except)).")
                    #expect(m.text.contains(have), "\(m.text): should have \(have)")
                    let said = m.text.components(separatedBy: ". ").last { $0.contains("crossed out") } ?? ""
                    for x in unplaced where read.reason(x) == .crossedOut {
                        crossedOut += 1
                        #expect(said.contains(Geometry.cellName(x.cell)) && said.contains(" \(x.digit)"), "\(m.text): \(x) was crossed out")
                    }
                } else if claim.contains(" only fit") {
                    fits += 1
                    let named = claim.components(separatedBy: " only")[0].split(separator: ",", maxSplits: 1)[1]
                    out = Geometry.houses[m.houses[0]].filter { read.values[$0] == 0 && !cells.contains($0) }
                        .flatMap { c in (1...9).filter { named.contains("\($0)") }.map { Candidate(c, $0) } }
                }
                for x in out {
                    #expect(read.reason(x) != nil, "\(m.text): nothing rules out \(x)")
                    let why = read.explanation(of: out.filter { read.reason($0) == read.reason(x) })
                    #expect(why.isEmpty || m.text.contains(why), "\(m.text): not \(x), as \(why)")
                    for r in read.rays([x]) where !r.from.isEmpty {
                        #expect(m.rays.contains { $0.from == r.from && Set(r.notes).isSubset(of: $0.notes) && $0.crossed.contains(x.cell) }, "\(m.text): no line for \(x)")
                    }
                }
            }
        }
        #expect(holds > 0 && fits > 0 && crossedOut > 0)
    }

    /// With every candidate noted, a single whose house still has the digit noted elsewhere waits:
    /// the guide first crosses out those notes, then places the single.
    @Test func notedSpotsAreCrossedOutBeforeTheSingle() throws {
        var crossed = 0
        for b in try Self.sample().filter({ $0.level <= .medium2 }) {
            var p = Player(b.puzzle, solution: BruteForce.solution(b.puzzle)!)
            let board = Board(b.puzzle)
            for d in 1...9 {
                let cells = (0..<81).filter { board.has($0, d) }
                if !cells.isEmpty { p.run(.setNote(digit: d, cells: cells, adding: true, kind: .grid)) }
            }
            var moves = 0
            while moves < 200, let m = p.next(level: b.rating.techniqueLevel), Self.scans(m) {
                moves += 1
                if m.kind == .place, let h = m.houses.first {
                    let bit = Mask.bit(m.digit)
                    let others = Geometry.houses[h].filter { $0 != m.cells[0] && p.journal.values[$0] == 0 && p.journal.notes[$0] & bit != 0 }
                    #expect(others.isEmpty, "placed \(m.digit) in \(Geometry.cellName(m.cells[0])) with notes in \(others.map(Geometry.cellName))")
                }
                if m.kind == .removeNotes { crossed += 1 }
                p.perform(m)
            }
        }
        #expect(crossed > 0)
    }

    /// Three spots in a box are worth noting when a pair the player has written is in two of them.
    @Test func threeSpotsAreNotedOnAPair() throws {
        // Box 1 has five empty cells and needs 1, 2, 3, 4 and 5. 5 fits only r1c1 and r2c2; 4 fits those and r3c3.
        let at = BoardReadingTests.at, none = BoardReadingTests.none
        var values = [UInt8](repeating: 0, count: 81), out = none
        for (c, d) in zip(at("r1c2 r1c3 r2c1 r3c2"), 6...9) { values[c] = UInt8(d) }
        for c in at("r2c3 r3c1") { out[c] = Mask.from([4, 5]) }
        out[at("r3c3")[0]] = Mask.bit(5)
        func move(_ notes: [DigitMask]) -> GuideMove? {
            GuidedSolve.scan(4, BoardReading(values: values, notes: notes, ruledOut: out), Set(Technique.allCases), near: nil)
        }
        #expect(move(none) == nil)
        #expect(move(BoardReadingTests.notes([("r1c1", [5])])) == nil, "half a pair")
        let m = try #require(move(BoardReadingTests.notes([("r1c1 r2c2", [5])])))
        #expect(m.kind == .addNotes && m.title == "Three on a pair")
        #expect(m.items == cands(at("r1c1 r2c2 r3c3"), 4))
        #expect(m.highlights == at("r1c1 r2c2").map { Highlight($0, 5, .pattern) })
        #expect(m.text == "4 has three spots left in box 1. 5's pair is in two of them, r1c1 and r2c2.")
    }

    /// A pair noted in one cell only isn't read as a single: the guide finishes the pair first.
    @Test func halfAPairIsFinishedFirst() throws {
        let b = try Self.sample().first { $0.level == .easy1 }!
        guard case .unique(let solution) = BruteForce.analyze(b.puzzle) else { return }
        var p = Player(b.puzzle, solution: solution)
        while let m = p.next() {
            guard m.title == "Pair", m.cells.count == 2 else { p.perform(m); continue }
            p.run(.toggleNote(digit: m.digit, cell: m.cells[0], kind: .grid, confirms: false))
            let rest = p.next()
            #expect(rest?.kind == .addNotes && rest?.digit == m.digit && rest?.cells == [m.cells[1]] && rest?.isPartDone == true)
            return
        }
        Issue.record("no pair")
    }

    /// A note the player worked out and crossed out of a pair or three isn't asked for again.
    @Test func aCrossedOutNoteIsNotAskedForAgain() throws {
        let b = try Self.sample().first { $0.level == .easy1 }!
        var p = Player(b.puzzle, solution: BruteForce.solution(b.puzzle)!)
        while let m = p.next() {
            p.perform(m)
            guard m.kind == .addNotes, let wrong = m.items.first(where: { p.solution[$0.cell] != $0.digit }) else { continue }
            p.run(.toggleNote(digit: wrong.digit, cell: wrong.cell, kind: .grid, confirms: false), asked: [wrong])
            #expect(p.next()?.items.contains(wrong) == false)
            return
        }
        Issue.record("no notes")
    }

    /// Taking notes out one at a time: the guide stays on the move until every one is out, even
    /// when an early removal opens up something else, and the move only loses the cells done.
    @Test func removalsAreFinishedFirst() throws {
        var checked = 0
        for b in try Self.sample().filter({ $0.level <= .hard1 }) {
            var p = Player(b.puzzle, solution: BruteForce.solution(b.puzzle)!)
            var moves = 0
            while let m = p.next(level: b.rating.techniqueLevel), moves < 400 {
                moves += 1
                guard m.kind == .removeNotes, m.cells.count >= 2 else { p.perform(m); continue }
                var left = m.cells
                while left.count > 1 {
                    p.run(.toggleNote(digit: m.digit, cell: left.removeFirst(), kind: .grid, confirms: false), asked: m.items)
                    let rest = p.next(level: b.rating.techniqueLevel)
                    #expect(rest.map { $0.continues(m) && $0.cells == left } == true, "\(m.text): then \(rest?.text ?? "nothing")")
                }
                p.perform(p.next(level: b.rating.techniqueLevel)!)
                checked += 1
            }
        }
        #expect(checked > 0)
    }

    /// When the guide moves on to a new digit, it picks one with a single in the box played in
    /// last, if there is one.
    @Test func nextDigitIsNearTheLastPlay() throws {
        var near = 0
        for b in try Self.sample().filter({ $0.level <= .medium2 }) {
            var p = Player(b.puzzle, solution: BruteForce.solution(b.puzzle)!)
            var last: Int?
            while let m = p.next(level: b.rating.techniqueLevel), Self.scans(m) {
                if let d = last, d != m.digit, let box = GuidedSolve.recentBoxes(p.journal).first {
                    let r = p.reading
                    let there = (1...9).filter { d in (0..<27).contains { let s = r.spots(d, in: $0); return s.count == 1 && Geometry.boxOf[s[0]] == box } }
                    if !there.isEmpty {
                        near += 1
                        #expect(there.contains(m.digit), "went to \(m.digit), not \(there) in box \(box + 1)")
                    }
                }
                last = m.digit
                p.perform(m)
            }
        }
        #expect(near > 0)
    }

    /// With a cell selected, a single in its box comes first, whatever digit was in hand.
    @Test func aSingleNearTheSelectedCellComesFirst() throws {
        let b = try Self.sample()[0]
        var p = Player(b.puzzle, solution: BruteForce.solution(b.puzzle)!)
        let r = p.reading
        for box in 0..<9 {
            guard (1...9).contains(where: { r.spots($0, in: 18 + box).count == 1 }) else { continue }
            p.guide = GuidedSolve()
            let next = p.guide.next(p.journal, givens: p.givens, solution: p.solution, near: Geometry.houses[18 + box][4])
            let m = try #require(next)
            #expect(m.title == "Single" && Geometry.boxOf[m.cells[0]] == box)
        }
    }

    /// A technique's shape explains each note it takes out: every one gets an arrow, from a cell
    /// that holds the digit and sees it.
    @Test func shapesPointAtEveryRemoval() throws {
        var seen: [Technique: Int] = [:]
        for b in try Self.sample() {
            var p = Player(b.puzzle, solution: BruteForce.solution(b.puzzle)!)
            var moves = 0
            while let m = p.next(level: b.rating.techniqueLevel), moves < 600 {
                moves += 1
                if let sh = m.shape, let t = m.technique {
                    seen[t, default: 0] += 1
                    for c in m.cells {
                        let into = sh.arrows.filter { $0.reaches.contains(c) }
                        #expect(!into.isEmpty, "\(t): no arrow to \(Geometry.cellName(c))")
                        for a in into { #expect(Geometry.sees(a.from, c), "\(t): arrow from \(Geometry.cellName(a.from)) to \(Geometry.cellName(c))") }
                    }
                    #expect(m.highlights.allSatisfy { $0.role == .ghost } && m.links.isEmpty)
                    // No two arrows from one cell lie on top of each other.
                    for a in sh.arrows {
                        #expect(sh.arrows.filter { $0.from == a.from && $0.reaches.contains(a.to) }.count == 1, "\(t): arrows overlap")
                    }
                }
                p.perform(m)
            }
        }
        // Wings, fish and kites all come up in the sample.
        for t in [Technique.xyWing, .wWing, .xWing, .skyscraper] { #expect(seen[t, default: 0] > 0, "no \(t)") }
    }

    @Test func trimKeepsTheCellsLeft() {
        #expect(GuidedSolve.trim([[1, 2, 3], [7]], to: [2, 3, 7]) == [[2, 3], [7]])
        #expect(GuidedSolve.trim([[1, 2, 3], [7]], to: [1, 3]) == [[1, 2, 3]])
        #expect(GuidedSolve.trim([[1, 2, 3], [7]], to: [7]) == [[7]])
    }

    /// A wrong digit comes out first.
    @Test func wrongDigitIsCleared() throws {
        let b = try Self.sample().first { $0.level == .easy1 }!
        guard case .unique(let solution) = BruteForce.analyze(b.puzzle) else { return }
        var p = Player(b.puzzle, solution: solution)
        let c = (0..<81).first { b.puzzle[$0] == 0 }!
        p.run(.place(digit: solution[c] % 9 + 1, cell: c))
        let m = p.next()
        #expect(m?.kind == .clear && m?.cells == [c] && m?.digit == solution[c] % 9 + 1)
        p.perform(m!)
        #expect(p.journal.values[c] == 0)
    }

    /// A drag joins two cells only when its line crosses nothing it would change.
    @Test func gesturesAvoidOtherCells() {
        var values = [UInt8](repeating: 0, count: 81)
        let notes = [DigitMask](repeating: 0, count: 81)
        // r1c1 and r1c3 with r1c2 empty between them: two taps.
        var m = GuideMove(.addNotes, cands([0, 2], 5), title: "", nudge: "", text: "")
        #expect(GuidedSolve.gestures(m, values: values, notes: notes, skipsClashes: true) == [[0], [2]])
        // With r1c2 filled: one drag.
        values[1] = 3
        #expect(GuidedSolve.gestures(m, values: values, notes: notes, skipsClashes: true) == [[0, 2]])
        // Neighbors always join; with drags off, every cell is a tap.
        m.items = cands([0, 1, 10], 5)
        values[1] = 0
        #expect(GuidedSolve.gestures(m, values: values, notes: notes, skipsClashes: true).count == 1)
        #expect(GuidedSolve.gestures(m, values: values, notes: notes, skipsClashes: true, drags: false) == [[0], [1], [10]])
    }
}
