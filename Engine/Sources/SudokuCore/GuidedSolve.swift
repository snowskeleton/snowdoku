/// Plans the next move of a solve, for hints and Guide Me alike: the next thing a player who works
/// with as few notes as they can would do on the board they see. The player makes every entry.
///
/// 1. **Fixes:** a wrong digit, notes that clash, a crossed-out note that was the answer.
/// 2. **One digit at a time**, the most placed first, but staying with the digit in hand and then
///    looking around where the player just played: place its singles, cross out its notes that a
///    pattern rules out, and note it where it has two spots left (or three, on a line or over a pair).
/// 3. **The solver's next step** toward a digit (`HumanSolver.nextNeededStep`), once no digit has any of
///    that: one to place, or a technique it needs.
///    The technique's notes are written first, only the ones it needs (`technique`).
///
/// What each cell can hold is `BoardReading`'s answer, so each reason is there for the player to
/// see. A move that's been started is finished before the board is read again: that's the planner's
/// only state, so on the same board a new one gives the same move, give or take the digit in hand.
///
/// The first two take well under a millisecond. The third can take a few hundred on the hardest
/// puzzles, so `plan` hands it back as a `Search` to run off the main thread; `next` does it all at once.
public struct GuidedSolve: Sendable {
    /// The last move given.
    public private(set) var current: GuideMove?
    /// The steps the last search looked ahead to, so the next one doesn't work them out again.
    private var ahead = HumanSolver.Lookahead()

    public init() {}

    /// What `plan` came to: the next move (nil when the puzzle is solved), or a search that will find it.
    public enum Plan: Sendable {
        case move(GuideMove?)
        case search(Search)
    }

    /// The solver's search for the next move. `run` it anywhere, then give what it found to `take`.
    public struct Search: Sendable {
        fileprivate let read: BoardReading, solver: HumanSolver, level: Level, givens: CellSet, solution: Grid
        fileprivate var ahead: HumanSolver.Lookahead

        /// What the search came to. In a cancelled task it stops early, and what it found isn't to be used.
        public func run() -> Found {
            var ahead = ahead
            let m = GuidedSolve.step(read, solver, level, givens: givens, &ahead) ?? GuidedSolve.answer(read, solution)
            return Found(move: m, ahead: ahead)
        }
    }

    public struct Found: Sendable {
        fileprivate let move: GuideMove?, ahead: HumanSolver.Lookahead
    }

    /// The next move, or nil when the puzzle is solved.
    /// - Parameters:
    ///   - solver: the techniques to use, and `level`, the puzzle's: harder ones only once those run out.
    ///   - near: the selected cell, whose box is looked at first for a single.
    public mutating func next(_ j: Journal, givens: CellSet, solution: Grid, solver: HumanSolver = .guide(),
                              level: Level = .beginner1, near: Int? = nil) -> GuideMove? {
        switch plan(j, givens: givens, solution: solution, solver: solver, level: level, near: near) {
        case .move(let m): m
        case .search(let s): take(s.run())
        }
    }

    /// Makes a search's move the one in hand, and gives it back.
    public mutating func take(_ found: Found) -> GuideMove? {
        current = found.move
        ahead = found.ahead
        return current
    }

    /// As `next`, but a search for the solver's next step is left to the caller.
    public mutating func plan(_ j: Journal, givens: CellSet, solution: Grid, solver: HumanSolver = .guide(),
                              level: Level = .beginner1, near: Int? = nil) -> Plan {
        // Before the check for a full board: one with a wrong digit isn't solved.
        if let c = (0..<81).first(where: { j.values[$0] != 0 && Int(j.values[$0]) != solution[$0] }) {
            let x = Candidate(c, Int(j.values[c]))
            var m = GuideMove(.clear, [x], title: "Wrong digit", nudge: "A digit is wrong.", text: "\(Geometry.cellName(c)) isn't \(x.digit).")
            m.isFix = true
            return .move(m)
        }
        guard j.values.contains(0) else { return .move(nil) }
        let hand = current?.digit
        current = current?.rest(j)
        if current != nil { return .move(current) }
        // A lesson's solver knows only what's been taught: early on, no pairs.
        let known = Set(solver.strategies.map(\.technique))
        let largest = known.contains(.nakedQuad) ? 4 : known.contains(.nakedTriple) ? 3 : known.contains(.pairSingleBox) ? 2 : 0
        let read = BoardReading(values: j.values, notes: j.notes, ruledOut: j.ruledOut, largest: largest)
        let digits = Self.digits(read, hand: hand, recent: Self.recentBoxes(j), near: near)
        current = Self.fix(j, read, solution, near: near)
            ?? digits.lazy.compactMap { Self.scan($0, read, known, near: near) }.first
        if current != nil { return .move(current) }
        return .search(Search(read: read, solver: solver, level: level, givens: givens, solution: solution, ahead: ahead))
    }

    // MARK: Fixes

    /// Notes that clash with a placed digit, else a note crossed out that was the answer.
    private static func fix(_ j: Journal, _ read: BoardReading, _ solution: Grid, near: Int?) -> GuideMove? {
        if let clash = ClashingNotes(values: j.values, notes: j.notes, near: near) {
            var m = GuideMove(.removeNotes, clash.notes, title: "Clash", nudge: clash.hintText(.nudge), text: clash.reason)
            m.isFix = true
            m.houses = [clash.house]
            m.rays = read.rays(clash.notes)
            return m
        }
        guard let c = (0..<81).first(where: { j.values[$0] == 0 && j.ruledOut[$0] & ~j.notes[$0] & Mask.bit(solution[$0]) != 0 }) else { return nil }
        var m = GuideMove(.addNotes, [Candidate(c, solution[c])], title: "Missing note", nudge: "A note you need is gone.",
                          text: "\(solution[c]) can still go there.")
        m.isFix = true
        return m
    }

    // MARK: One digit at a time

    /// The digits not yet all placed, in the order to look at them: the most placed first (the lower
    /// digit on a tie), after any with a single where the player last played, after the one in hand.
    /// One with a single in the selected cell's box beats them all.
    static func digits(_ read: BoardReading, hand: Int?, recent: [Int], near: Int?) -> [Int] {
        let count = (0...9).map { d in read.values.count { $0 == d } }
        var ds = (1...9).filter { count[$0] < 9 }.sorted { (count[$0], -$0) > (count[$1], -$1) }
        func first(_ d: Int?) {
            guard let d, let i = ds.firstIndex(of: d) else { return }
            ds.insert(ds.remove(at: i), at: 0)
        }
        let boxes = ds.map { d in (digit: d, boxes: Set(singles(d, read).map { Geometry.boxOf[$0.cell] })) }
        func single(in box: Int) -> Int? { boxes.first { $0.boxes.contains(box) }?.digit }
        for b in recent.reversed() { first(single(in: b)) }
        first(hand)
        first(near.flatMap { single(in: Geometry.boxOf[$0]) })
        return ds
    }

    /// The boxes digits were last placed in, the latest first.
    static func recentBoxes(_ j: Journal) -> [Int] {
        var out: [Int] = []
        for i in j.timeline.prefix(j.cursor).reversed() {
            guard case .action(let a) = j.entries[i].kind else { continue }
            for ch in a.changes where ch.before.value == 0 && ch.after.value != 0 && !out.contains(Geometry.boxOf[ch.cell]) {
                out.append(Geometry.boxOf[ch.cell])
            }
        }
        return out
    }

    /// Where `d` has one spot left in a house. Boxes first, as a player scans them.
    private static func singles(_ d: Int, _ read: BoardReading) -> [(cell: Int, house: Int)] {
        (Array(18..<27) + Array(0..<18)).compactMap { h in
            let s = read.spots(d, in: h)
            return s.count == 1 ? (s[0], h) : nil
        }
    }

    /// The next thing to do for digit `d`: a single, else a cross-out, else notes. A triple or quad waits for
    /// `step`: a cell with one digit left is easier.
    static func scan(_ d: Int, _ read: BoardReading, _ known: Set<Technique>, near: Int?) -> GuideMove? {
        if let m = single(d, read, near: near), known.contains(m.technique!) { return m }
        if read.stale.isEmpty { return known.contains(.pairSingleBox) ? mark(d, read) : nil }
        if case .subset(_, let cells, _)? = read.reason(read.stale[0]), cells.count > 2 { return nil }
        return read.stale[0].digit == d ? crossOut(read) : nil
    }

    private static func single(_ d: Int, _ read: BoardReading, near: Int?) -> GuideMove? {
        let all = singles(d, read), box = near.map { Geometry.boxOf[$0] }
        guard let (c, h) = all.first(where: { Geometry.boxOf[$0.cell] == box }) ?? all.first else { return nil }
        let others = Geometry.houses[h].filter { $0 != c && read.values[$0] == 0 }
        let t: Technique = others.isEmpty ? .fullHouse : h >= 18 ? .hiddenSingleBox : .hiddenSingleLine
        var m = GuideMove(.place, [Candidate(c, d)], title: "Single", technique: t, nudge: GuideMove.nudge(places: true, t.difficulty), about: GuideMove.about(t),
                          text: "\(Geometry.cellName(c)) is the only spot left for \(d) in \(Geometry.houseName(h)).")
        m.explain(cands(others, d), read)
        m.answer = m.text
        m.houses = [h]
        return m
    }

    /// The notes one pattern rules out.
    private static func crossOut(_ read: BoardReading) -> GuideMove? {
        guard let x = read.stale.first, let why = read.reason(x) else { return nil }
        let t: Technique
        switch why {
        case .confined(let h, _, _): t = h >= 18 ? .pointing : .claiming
        case .subset(_, let cells, _):
            let inside = cells.contains(x.cell)
            t = switch cells.count {
            case 2: inside ? .hiddenPair : .nakedPair
            case 3: inside ? .hiddenTriple : .nakedTriple
            default: inside ? .hiddenQuad : .nakedQuad
            }
        case .placed, .crossedOut: return nil
        }
        var m = GuideMove(.removeNotes, read.stale, title: t.name, technique: t, nudge: GuideMove.nudge(places: false, t.difficulty), about: GuideMove.about(t), text: "")
        m.explain(read.stale, read)
        m.houses = why.houses
        return m
    }

    /// `d`'s spots in a house, when they're worth noting: two in a box, two or three that share another house
    /// too, or three in a box where two of them already hold another digit's pair (a triple starts that way).
    private static func mark(_ d: Int, _ read: BoardReading) -> GuideMove? {
        for h in Array(18..<27) + Array(0..<18) {
            let spots = read.spots(d, in: h)
            guard (2...3).contains(spots.count), !spots.allSatisfy({ read.noted(d, $0) }) else { continue }
            let two = spots.count == 2, name = Geometry.houseName(h)
            let shared = Geometry.sharedHouses(spots).first { $0 != h }
            let pair = two || shared != nil || h < 18 ? nil : read.pair(in: h, within: spots)
            guard shared != nil || two && h >= 18 || pair != nil else { continue }
            var text = "\(d) has \(two ? "two" : "three") spots left in \(name)"
            if let shared { text += ", \(two ? "both" : "all") in \(Geometry.houseName(shared))" }
            if let pair { text += ". \(pair.digit)'s pair is in two of them, \(UnfinishedNotes.list(pair.cells.map(Geometry.cellName)))" }
            let kind = shared != nil && !two ? ", all in line" : pair != nil ? ", two of them on another digit's pair" : ""
            var m = GuideMove(.addNotes, cands(spots.filter { !read.noted(d, $0) }, d),
                              title: two ? "Pair" : pair != nil ? "Three on a pair" : "Three in line", nudge: "There's a digit to note.",
                              about: "Find a digit with only \(two ? "two" : "three") spots left in a \(h >= 18 ? "box" : h < 9 ? "row" : "column")\(kind).",
                              text: text + ".")
            m.explain(cands(Geometry.houses[h].filter { !spots.contains($0) && read.values[$0] == 0 }, d), read)
            m.houses = [h]
            if let pair { m.highlights = pair.cells.map { Highlight($0, pair.digit, .pattern) } }
            return m
        }
        return nil
    }

    // MARK: Techniques

    /// The solver's next step on what the board can hold. Pair Singles are left to `scan`, which takes them
    /// a move at a time, unless the solver knows nothing else that works.
    private static func step(_ read: BoardReading, _ solver: HumanSolver, _ level: Level, givens: CellSet,
                             _ ahead: inout HumanSolver.Lookahead) -> GuideMove? {
        let board = Board(values: read.values, candidates: read.candidates, givens: givens)
        let simple = HumanSolver(strategies: solver.strategies.filter { ![.pairSingleBox, .pairSingleLine].contains($0.technique) })
        // While notes wait to be crossed out, all that matters is whether a digit can go in first.
        let s = (read.stale.isEmpty ? simple.nextNeededStep(board, level: level, &ahead) : simple.nextStep(board, level: level))
            ?? solver.nextStep(board, level: level)
        // A triple or quad's cross-outs, unless a digit can go in without them.
        if !read.stale.isEmpty, s?.placements.isEmpty != false { return crossOut(read) }
        return s.map { technique($0, read) }
    }

    /// A technique's step as something to do on this board: write the notes it needs, and only
    /// those, then carry it out.
    private static func technique(_ s: Step, _ read: BoardReading) -> GuideMove {
        let t = s.technique
        func missing(_ xs: [Candidate]) -> [Candidate] {
            var out: [Candidate] = []
            for x in xs where read.candidates[x.cell] & Mask.bit(x.digit) != 0 && !read.noted(x.digit, x.cell) && !out.contains(x) { out.append(x) }
            return out
        }
        // Digit 0 is a whole cell.
        let pattern = s.highlights.filter { $0.role != .ghost }.map { Candidate($0.cell, $0.digit) }
        let all = pattern + s.placements + s.eliminations, on = Set(pattern.map(\.cell)).sorted()
        let naked = [.nakedPair, .nakedTriple, .nakedQuad, .lockedPair, .lockedTriple].contains(t)
        var need: [Candidate] = [], why = ""
        switch t {
        case .fullHouse, .nakedSingle, .hiddenSingleBox, .hiddenSingleLine, .pairSingleBox, .pairSingleLine: break
        case .pointing, .claiming, .hiddenPair, .hiddenTriple, .hiddenQuad, .nakedPair, .nakedTriple, .nakedQuad, .lockedPair, .lockedTriple:
            // Once it's written, the reading takes care of the rest.
            need = missing(pattern)
            let ds = UnfinishedNotes.list(Set(pattern.map(\.digit)).sorted().map(String.init)), cs = UnfinishedNotes.list(on.map(Geometry.cellName))
            why = naked ? "\(cs) can hold only \(ds)."
                : "In \(Geometry.houseName(s.houses[0])), \(ds) only fit\(Set(pattern.map(\.digit)).count == 1 ? "s" : "") in \(cs)."
        default:
            let digits = Set(all.map(\.digit)), empty = (0..<81).filter { read.values[$0] == 0 }
            if digits.count == 1, t != .bugPlusOne, let d = digits.first {
                need = missing(cands(empty, d))
                why = "\(t.name) needs every spot left for \(d)."
            } else {
                // BUG+1 is about every cell left.
                let cells = t == .bugPlusOne ? empty : Set(all.map(\.cell)).sorted()
                need = missing(cells.flatMap { c in Mask.digits(read.candidates[c]).map { Candidate(c, $0) } })
                why = "\(t.name) needs full notes in \(cells == empty ? "every cell" : cells.count > 6 ? "its cells" : UnfinishedNotes.list(cells.map(Geometry.cellName)))."
            }
        }
        if !need.isEmpty {
            var m = GuideMove(.addNotes, need, title: t.name, technique: t, nudge: "It's time for a few more notes.",
                              about: "\(t.name) is next. It needs notes you don't have yet.", text: why)
            m.houses = s.houses
            if naked {
                // All of them, not just the ones still to note: the reasons are about each.
                m.highlights = on.map { Highlight($0, 0, .pattern) }
                m.explain(cells: on, read)
            } else if [.hiddenPair, .hiddenTriple, .hiddenQuad].contains(t), let h = s.houses.first {
                let others = Geometry.houses[h].filter { read.values[$0] == 0 && !on.contains($0) }, digits = Set(pattern.map(\.digit)).sorted()
                m.explain(digits.flatMap { cands(others, $0) }, read)
                m.scan = scan(for: digits, in: h, others: others, read)
            }
            return m
        }
        var m = GuideMove(s, values: read.values, notes: read.notes)
        if t == .nakedSingle {
            m.explain(cells: m.cells, read)
            m.answer = m.text
        }
        return m
    }

    /// How a player finds a hidden subset without noting what each cell can hold: by asking where its
    /// digits go in `h`. The clue is the houses that have all of them and so close off several of
    /// `others`, the cells the digits stay out of, at once.
    static func scan(for digits: [Int], in h: Int, others: [Int], _ read: BoardReading) -> String {
        let ds = UnfinishedNotes.list(digits.map(String.init)), name = Geometry.houseName(h)
        let full = (0..<27).filter { k in k != h && digits.allSatisfy { read.isPlaced($0, in: k) } }
        var open = Set(others), clues: [Int] = []
        // The one that closes off the most, each time, and no more than three: a longer list is no clue.
        // Ties go to the first, so the words don't change.
        while clues.count < 3, let k = full.max(by: { (open.intersection(Geometry.houses[$0]).count, -$0) < (open.intersection(Geometry.houses[$1]).count, -$1) }),
              !open.isDisjoint(with: Geometry.houses[k]) {
            clues.append(k)
            open.subtract(Geometry.houses[k])
        }
        guard !clues.isEmpty else { return "Where can \(ds) go in \(name)?" }
        let both = clues.count == 1 ? "has" : clues.count == 2 ? "both have" : "all have"
        return "\(UnfinishedNotes.list(clues.map(Geometry.houseName)).sentenceCase) \(both) \(ds). Where can they go in \(name)?"
    }

    /// When nothing the solver knows works.
    private static func answer(_ read: BoardReading, _ solution: Grid) -> GuideMove {
        let c = (0..<81).filter { read.values[$0] == 0 }.min { read.candidates[$0].nonzeroBitCount < read.candidates[$1].nonzeroBitCount }!
        var m = GuideMove(.place, [Candidate(c, solution[c])], title: Technique.bruteForce.name, technique: .bruteForce,
                          nudge: "You can place a digit, but no technique finds it.", text: "No technique works here. \(Geometry.cellName(c)) is \(solution[c]).")
        m.answer = m.text
        return m
    }
}

extension GuideMove {
    /// Adds why `out` can't be, in words and drawn.
    fileprivate mutating func explain(_ out: [Candidate], _ read: BoardReading) {
        let why = read.explanation(of: out)
        text += text.isEmpty || why.isEmpty ? why : " " + why
        rays = read.rays(out)
    }

    /// Adds why `cells` can hold only what's left in them, in words and drawn.
    fileprivate mutating func explain(cells: [Int], _ read: BoardReading) {
        text += " " + read.explanation(ofCells: cells)
        rays = read.rays(read.excluded(from: cells))
    }
}
