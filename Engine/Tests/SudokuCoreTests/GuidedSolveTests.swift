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

        var position: GuidedSolve.Position {
            GuidedSolve.Position(values: journal.values, notes: journal.notes, ruledOut: journal.ruledOut,
                                 everNoted: journal.everNoted, givens: givens, solution: solution)
        }

        mutating func next(level: Level = .beginner1) -> GuideMove? {
            guide.next(position, level: level)
        }

        mutating func run(_ command: Command) {
            switch BoardRules.resolve(command, in: journal, settings: settings) {
            case let .apply(resolved, changes): journal.append(Action(source: .player, command: resolved, changes: changes), at: 0)
            case .undo: journal.undo(at: 0)
            case .nothing, .refuse: break
            }
        }

        /// Carries out `m` with its gestures. Returns the cells whose notes or digit changed.
        @discardableResult
        mutating func perform(_ m: GuideMove) -> Set<Int> {
            let before = journal.board
            let gestures = GuidedSolve.gestures(m, values: journal.values, notes: journal.notes, skipsClashes: settings.skipClashingNotes)
            for g in gestures {
                switch m.kind {
                case .place, .clear:
                    run(.place(digit: m.digit, cell: g[0]))
                case .addNotes, .removeNotes:
                    if g.count == 1 {
                        run(.toggleNote(digit: m.digit, cell: g[0], kind: .grid, confirms: false))
                    } else {
                        var cells: [Int] = []
                        for (a, b) in zip(g, g.dropFirst()) {
                            for c in GuidedSolve.crossed(a, b).sorted() where !cells.contains(c) { cells.append(c) }
                        }
                        let adding = journal.notes[g[0]] & Mask.bit(m.digit) == 0
                        run(.setNote(digit: m.digit, cells: cells, adding: adding, kind: .grid))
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

    /// Two puzzles of each level up to Expert 4, so every stage gets used.
    static func sample() throws -> [BankedPuzzle] {
        let bank = try bank()
        return Level.allCases.filter { $0 <= .expert4 }.flatMap { l in bank.filter { $0.level == l }.prefix(2) }
    }

    @Test func followingTheGuideSolves() throws {
        let puzzles = try Self.sample()
        #expect(puzzles.count >= 30)
        let failures = Locked<[String]>([])
        let stagesSeen = Locked<Set<String>>([])
        // Four workers at most: the machine is in use during the day.
        DispatchQueue.concurrentPerform(iterations: 4) { w in for i in stride(from: w, to: puzzles.count, by: 4) {
            let b = puzzles[i]
            guard case .unique(let solution) = BruteForce.analyze(b.puzzle) else { continue }
            var p = Player(b.puzzle, solution: solution)
            var moves = 0
            var hist: [String: Int] = [:]
            func fail(_ s: String) { failures.with { $0.append("\(b.puzzle.string) [\(b.level.name)] move \(moves): \(s)") } }
            while let m = p.next(level: b.rating.techniqueLevel) {
                moves += 1
                stagesSeen.with { _ = $0.insert(m.stage.rawValue) }
                hist[m.stage.rawValue + (m.technique.map { ":" + $0.rawValue } ?? ""), default: 0] += 1
                guard moves < 2000 else { fail("no end"); break }
                // A player who follows the guide never needs fixing.
                if m.stage == .fix { fail("fix: \(m.text)"); break }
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
            if ProcessInfo.processInfo.environment["GUIDE_STATS"] != nil { print("GUIDE \(b.level.name) moves \(moves) \(hist.sorted { $0.key < $1.key })") }
        } }
        let bad = failures.with { $0 }
        #expect(bad.isEmpty, "\(bad.count) failed: \(bad.prefix(5).joined(separator: "\n"))")
        let seen = stagesSeen.with { $0 }
        for s in ["single", "pair", "fullNotes", "technique"] { #expect(seen.contains(s), "never saw \(s)") }
    }

    /// One digit at a time: the guide moves to another digit only once the one before has no
    /// single and no marks left to write, and it starts with the most placed digit.
    @Test func oneDigitAtATime() throws {
        for b in try Self.sample().filter({ $0.level <= .medium2 }) {
            guard case .unique(let solution) = BruteForce.analyze(b.puzzle) else { continue }
            var p = Player(b.puzzle, solution: solution)
            var last: Int?
            var first = true
            while let m = p.next(level: b.rating.techniqueLevel), m.stage == .single || m.stage == .pair {
                if first {
                    let counts = (1...9).map { d in b.puzzle.cells.filter { $0 == d }.count }
                    let most = counts.max()!
                    let leaders = (1...9).filter { counts[$0 - 1] == most }
                    // The most placed digit with any work; the first of them has some on nearly every board.
                    #expect(leaders.contains(m.digit) || GuidedSolve.work(leaders[0], p.position, Self.cand(p)) == nil,
                            "started with \(m.digit), not \(leaders)")
                    first = false
                }
                if let d = last, d != m.digit {
                    #expect(GuidedSolve.work(d, p.position, Self.cand(p)) == nil, "left \(d) for \(m.digit) with work to do")
                }
                last = m.digit
                p.perform(m)
            }
        }
    }

    /// Each ray starts at its cause (a placed copy of the digit, or cells noting it), runs along its
    /// row or column, and crosses only empty cells. A single's rays cross every other cell in its house.
    @Test func raysPointFromTheirCause() throws {
        for b in try Self.sample().filter({ $0.level <= .hard1 }) {
            guard case .unique(let solution) = BruteForce.analyze(b.puzzle) else { continue }
            var p = Player(b.puzzle, solution: solution)
            var moves = 0
            while let m = p.next(level: b.rating.techniqueLevel), moves < 400 {
                moves += 1
                let values = p.position.values, notes = p.position.notes, d = m.digit
                for r in m.rays {
                    #expect(!r.crossed.isEmpty)
                    if r.from.isEmpty {
                        // The player's own eliminations.
                        #expect(r.line == nil && r.crossed.allSatisfy { p.position.ruledOut[$0] & Mask.bit(d) != 0 }, "\(m.text): \(r)")
                        continue
                    }
                    let placed = r.from.count == 1 && values[r.from[0]] == UInt8(d)
                    if !placed {
                        // Marks or a lock: noted cells in one box, or a subset written in one row or column.
                        #expect(r.from.allSatisfy { values[$0] == 0 && notes[$0] != 0 }, "\(m.text): \(r)")
                        #expect(!Geometry.sharedHouses(r.from).isEmpty, "\(m.text): \(r)")
                    }
                    #expect(r.crossed.allSatisfy { values[$0] == 0 }, "\(m.text): \(r)")
                    if let line = r.line {
                        #expect(line < 18)
                        #expect((r.from + r.crossed).allSatisfy { Geometry.houseSets[line].contains($0) }, "\(m.text): \(r)")
                    } else if placed {
                        #expect(r.crossed.allSatisfy { Geometry.boxOf[$0] == Geometry.boxOf[r.from[0]] }, "\(m.text): \(r)")
                    }
                }
                if m.stage == .single, let h = m.houses.first {
                    let others = Set(Geometry.houses[h].filter { values[$0] == 0 && $0 != m.cells[0] })
                    let miss = others.subtracting(m.rays.flatMap(\.crossed))
                    #expect(miss.isEmpty, "\(m.text) leaves out \(miss.map(Geometry.cellName))")
                }
                p.perform(m)
            }
        }
    }

    static func cand(_ p: Player) -> [DigitMask] {
        GuidedSolve.candidates(values: p.journal.values, notes: p.journal.notes, ruledOut: p.journal.ruledOut)
    }

    /// With every candidate noted, a single whose house still has the digit noted elsewhere waits:
    /// the guide first crosses out those notes, then places the single.
    @Test func notedSpotsAreCrossedOutBeforeTheSingle() throws {
        var crossed = 0
        for b in try Self.sample().filter({ $0.level <= .medium2 }) {
            guard case .unique(let solution) = BruteForce.analyze(b.puzzle) else { continue }
            var p = Player(b.puzzle, solution: solution)
            let board = Board(b.puzzle)
            for d in 1...9 {
                let cells = (0..<81).filter { board.has($0, d) }
                if !cells.isEmpty { p.run(.setNote(digit: d, cells: cells, adding: true, kind: .grid)) }
            }
            var moves = 0
            while moves < 200, let m = p.next(level: b.rating.techniqueLevel), m.stage == .single || m.stage == .pair {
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

    /// A pair noted in one cell only isn't read as a single: the guide finishes the pair first.
    @Test func halfAPairIsFinishedFirst() throws {
        let b = try Self.sample().first { $0.level == .easy1 }!
        guard case .unique(let solution) = BruteForce.analyze(b.puzzle) else { return }
        var p = Player(b.puzzle, solution: solution)
        while let m = p.next() {
            guard m.kind == .addNotes, m.stage == .pair, m.cells.count == 2 else { p.perform(m); continue }
            p.run(.toggleNote(digit: m.digit, cell: m.cells[0], kind: .grid, confirms: false))
            let rest = p.next()
            #expect(rest?.kind == .addNotes && rest?.digit == m.digit && rest?.cells == [m.cells[1]])
            return
        }
        Issue.record("no pair")
    }

    /// A wrong digit comes out first.
    /// Taking notes out one at a time: the guide stays on the move until every one is out, even
    /// when an early removal opens up something else, and the move only loses the cells done.
    @Test func removalsAreFinishedFirst() throws {
        var checked = 0
        for b in try Self.sample().filter({ $0.level <= .hard1 }) {
            guard case .unique(let solution) = BruteForce.analyze(b.puzzle) else { continue }
            var p = Player(b.puzzle, solution: solution)
            var moves = 0
            while let m = p.next(level: b.rating.techniqueLevel), moves < 400 {
                moves += 1
                guard m.kind == .removeNotes, m.cells.count >= 2 else { p.perform(m); continue }
                var left = m.cells
                while left.count > 1 {
                    p.run(.toggleNote(digit: m.digit, cell: left.removeFirst(), kind: .grid, confirms: false))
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
    /// last, if any digit left in the round has one there.
    @Test func nextDigitIsNearTheLastPlay() throws {
        var switched = 0, near = 0
        for b in try Self.sample().filter({ $0.level <= .medium2 }) {
            guard case .unique(let solution) = BruteForce.analyze(b.puzzle) else { continue }
            var p = Player(b.puzzle, solution: solution)
            var last: Int?
            while let m = p.next(level: b.rating.techniqueLevel), m.stage == .single || m.stage == .pair {
                if let d = last, d != m.digit, let box = p.guide.recentBoxes.first {
                    switched += 1
                    let cand = Self.cand(p)
                    let left = p.guide.round[p.guide.position...]
                    let there = left.filter { GuidedSolve.singleCells($0, p.journal.values, cand).contains { Geometry.boxOf[$0] == box } }
                    if !there.isEmpty {
                        near += 1
                        #expect(there.contains(m.digit), "went to \(m.digit), not \(there) in box \(box + 1)")
                    }
                }
                last = m.digit
                p.perform(m)
            }
        }
        #expect(switched > 0 && near > 0)
    }

    /// A technique's shape explains each note it takes out: every one gets an arrow, from a cell
    /// that holds the digit and sees it.
    @Test func shapesPointAtEveryRemoval() throws {
        var seen: [Technique: Int] = [:]
        for b in try Self.sample() {
            guard case .unique(let solution) = BruteForce.analyze(b.puzzle) else { continue }
            var p = Player(b.puzzle, solution: solution)
            var moves = 0
            while let m = p.next(level: b.rating.techniqueLevel), moves < 600 {
                moves += 1
                if let sh = m.shape, let t = m.technique {
                    seen[t, default: 0] += 1
                    let notes = p.journal.notes
                    for c in m.cells {
                        let into = sh.arrows.filter { $0.reaches.contains(c) }
                        #expect(!into.isEmpty, "\(t): no arrow to \(Geometry.cellName(c))")
                        for a in into {
                            #expect(Geometry.sees(a.from, c) && notes[a.from] & Mask.bit(m.digit) != 0,
                                    "\(t): arrow from \(Geometry.cellName(a.from)) to \(Geometry.cellName(c))")
                        }
                    }
                    #expect(m.highlights.isEmpty && m.links.isEmpty)
                    // No two arrows from one cell lie on top of each other.
                    for a in sh.arrows {
                        #expect(sh.arrows.filter { $0.from == a.from && $0.reaches.contains(a.to) }.count == 1, "\(t): arrows overlap")
                    }
                }
                p.perform(m)
            }
        }
        // Wings, fish, kites and pairs all come up in the sample.
        for t in [Technique.xyWing, .wWing, .xWing, .skyscraper, .nakedPair] { #expect(seen[t, default: 0] > 0, "no \(t)") }
    }

    /// A row or column's spots are noted as a box's marks only once no box can be read on its own:
    /// a player scans boxes first, and box marks found first often explain the box by itself.
    @Test func boxesAreReadBeforeLines() throws {
        var checked = 0
        for b in try Self.sample().filter({ $0.level <= .hard1 }) {
            guard case .unique(let solution) = BruteForce.analyze(b.puzzle) else { continue }
            var p = Player(b.puzzle, solution: solution)
            var moves = 0
            while let m = p.next(level: b.rating.techniqueLevel), moves < 400 {
                moves += 1
                if m.stage == .pair, m.kind == .addNotes, m.houses.count == 2 {
                    checked += 1
                    let j = p.journal, bit = Mask.bit(m.digit)
                    let cand = GuidedSolve.candidates(values: j.values, notes: j.notes, ruledOut: j.ruledOut)
                    for box in 18..<27 where !GuidedSolve.placed(m.digit, in: box, j.values)
                        && !Geometry.houses[box].contains(where: { j.values[$0] == 0 && j.notes[$0] & bit != 0 }) {
                        let s = GuidedSolve.spots(m.digit, box, j.values, cand)
                        #expect(s.count != 2 && !(s.count == 3 && !GuidedSolve.aligned(s).isEmpty), "\(m.text): box \(box - 17) first")
                    }
                }
                p.perform(m)
            }
        }
        #expect(checked > 0)
    }

    @Test func trimKeepsTheCellsLeft() {
        #expect(GuidedSolve.trim([[1, 2, 3], [7]], to: [2, 3, 7]) == [[2, 3], [7]])
        #expect(GuidedSolve.trim([[1, 2, 3], [7]], to: [1, 3]) == [[1, 2, 3]])
        #expect(GuidedSolve.trim([[1, 2, 3], [7]], to: [7]) == [[7]])
    }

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
        var m = GuideMove(.addNotes, .pair, digit: 5, cells: [0, 2], text: "")
        #expect(GuidedSolve.gestures(m, values: values, notes: notes, skipsClashes: true) == [[0], [2]])
        // With r1c2 filled: one drag.
        values[1] = 3
        #expect(GuidedSolve.gestures(m, values: values, notes: notes, skipsClashes: true) == [[0, 2]])
        // Neighbors always join; with drags off, every cell is a tap.
        m.cells = [0, 1, 10]
        values[1] = 0
        #expect(GuidedSolve.gestures(m, values: values, notes: notes, skipsClashes: true).count == 1)
        #expect(GuidedSolve.gestures(m, values: values, notes: notes, skipsClashes: true, drags: false) == [[0], [1], [10]])
    }
}

private final class Locked<T>: @unchecked Sendable {
    private let lock = NSLock()
    private var value: T
    init(_ v: T) { value = v }
    func with<R>(_ f: (inout T) -> R) -> R { lock.lock(); defer { lock.unlock() }; return f(&value) }
}
