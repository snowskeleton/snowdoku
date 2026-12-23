import Foundation

/// One thing for the player to do next in a guided solve: its digit, the cells, and why. The
/// player makes every entry. The guide only points.
public struct GuideMove: Sendable, Equatable {
    public enum Kind: Sendable, Equatable {
        /// Place `digit` in the cell.
        case place
        /// Note `digit` in each cell.
        case addNotes
        /// Take `digit`'s note out of each cell.
        case removeNotes
        /// The cell holds `digit`, which is wrong: enter it again to take it out.
        case clear
    }

    /// Where the move comes from, in the order the guide works.
    public enum Stage: String, Sendable {
        /// A wrong digit to take out, or a needed note to put back.
        case fix
        /// A digit's only spot in a box, row or column.
        case single
        /// A digit's two spots in a box (or three on one line), noted.
        case pair
        /// Every spot of a digit noted, once singles and pairs run out.
        case fullNotes
        /// A technique, found as a hint finds it, once every candidate is noted.
        case technique
    }

    public var kind: Kind
    public var stage: Stage
    public var digit: Int
    /// The cells still to change, in the order to change them.
    public var cells: [Int]
    /// The technique, at the technique stage.
    public var technique: Technique?
    /// Why: the reasoning behind the move, for the player to read.
    public var text: String
    /// What to draw: the cells and notes the reasoning uses.
    public var highlights: [Highlight]
    /// The house a single or pair is in (not drawn: a lit-up box hides the one-cell-left pattern).
    public var houses: [Int]
    /// A chain's links.
    public var links: [ChainLink]
    /// Where each cell the reasoning rules out gets ruled out from: a single's or pair's reasons, one
    /// ray per reason (`GuideRay`).
    public var rays: [GuideRay]
    /// A technique's shape (a wing, a fish, a pair), drawn in place of its highlights.
    public var shape: GuideShape?

    public init(_ kind: Kind, _ stage: Stage, digit: Int, cells: [Int], technique: Technique? = nil, text: String,
                highlights: [Highlight] = [], houses: [Int] = [], links: [ChainLink] = [], rays: [GuideRay] = [],
                shape: GuideShape? = nil) {
        self.kind = kind; self.stage = stage; self.digit = digit; self.cells = cells; self.technique = technique
        self.text = text; self.highlights = highlights; self.houses = houses; self.links = links; self.rays = rays
        self.shape = shape
    }

    /// Whether the move writes notes (a drag), rather than a digit.
    public var isNotes: Bool { kind == .addNotes || kind == .removeNotes }

    /// Whether this is `old` still being made: the same move, with some of its cells done.
    public func continues(_ old: GuideMove) -> Bool {
        kind == old.kind && stage == old.stage && digit == old.digit && text == old.text && Set(cells).isSubset(of: old.cells)
    }
}

/// One reason a guided move's digit can't go in some cells, drawn as a line from what causes it
/// across the cells it rules out.
public struct GuideRay: Sendable, Equatable {
    /// The cause: a placed copy of the digit, or the cells holding a box's marks or a lock. Empty when
    /// the player ruled the cells out themselves.
    public var from: [Int]
    /// The row or column (0–17) the line runs along, from `from` to the farthest of `crossed`. Nil
    /// when the cause sees the cells through their box: they're crossed off with no line.
    public var line: Int?
    /// The cells it rules out.
    public var crossed: [Int]
    /// For a lock, its two digits, whose notes in `from` are the cause. For a hidden subset's ray,
    /// the one digit it's about. Empty otherwise: the cause is the move's own digit.
    public var digits: [Int]

    public init(from: [Int], line: Int?, crossed: [Int], digits: [Int] = []) {
        self.from = from; self.line = line; self.crossed = crossed; self.digits = digits
    }
}

/// A technique's shape, for removing one digit: the pattern's cells framed and joined where they
/// hold each other, then arrows from every cell that might hold `digit` to each cell it comes out
/// of, so the arrows meet there. Drawn in place of the step's highlights.
public struct GuideShape: Sendable, Equatable {
    /// The two colors: the pattern (a pivot, a fish's corners, a pair) and the cells that might
    /// hold `digit` at its ends (wings, fins, a kite's ends), with the arrows.
    public enum Tone: Sendable, Equatable { case core, end }

    /// One line between two cells: a join of the pattern, or an arrow.
    public struct Segment: Sendable, Equatable {
        public var from: Int
        public var to: Int
        /// A weak link (a kite's two middle cells): dashed.
        public var weak: Bool
        /// An arrow's nearer cells it also takes the digit out of, on its way to `to`.
        public var passes: [Int]
        public init(_ from: Int, _ to: Int, weak: Bool = false, passes: [Int] = []) {
            self.from = from; self.to = to; self.weak = weak; self.passes = passes
        }

        /// The cells it takes the digit out of: `to` and the ones it passes.
        public var reaches: [Int] { passes + [to] }
    }

    public var digit: Int
    /// Cells framed in the core color, then the ones framed in the end color.
    public var core: [Int]
    public var ends: [Int]
    /// The pattern's lines, drawn first, in the core color.
    public var joins: [Segment]
    /// Then the arrows, in the end color, from a cell that might hold `digit` to a cell it comes
    /// out of (all of them, even once some are done).
    public var arrows: [Segment]
    /// The pattern's notes, colored by tone.
    public var notes: [Candidate: Tone]

    public init(digit: Int, core: [Int], ends: [Int], joins: [Segment], arrows: [Segment], notes: [Candidate: Tone]) {
        self.digit = digit; self.core = core; self.ends = ends; self.joins = joins; self.arrows = arrows; self.notes = notes
    }

    /// The shape of step `s` taking `z` out, if it has one: its notes come out of cells outside the
    /// pattern that see the cells holding `z`.
    init?(_ s: Step, digit z: Int, notes: [DigitMask]) {
        let targets = s.eliminations.filter { $0.digit == z }.map(\.cell)
        guard !targets.isEmpty else { return nil }
        func cells(_ role: Highlight.Role) -> [Int] {
            var out: [Int] = []
            for h in s.highlights where h.role == role && !out.contains(h.cell) { out.append(h.cell) }
            return out
        }
        let bit = Mask.bit(z)
        func holds(_ c: Int) -> Bool { notes[c] & bit != 0 }
        /// Consecutive cells joined, in board order.
        func chain(_ cs: [Int]) -> [Segment] {
            let sorted = cs.sorted()
            return zip(sorted, sorted.dropFirst()).map { Segment($0, $1) }
        }
        /// An arrow from each source that sees each target.
        func arrows(_ sources: [Int], sees: (Int, Int) -> Bool = Geometry.sees) -> [Segment] {
            targets.flatMap { t in sources.filter { sees($0, t) }.map { Segment($0, t) } }
        }
        var tones: [Candidate: Tone] = [:]
        let pattern = cells(.pattern) + cells(.secondary) + cells(.fin)
        guard targets.allSatisfy({ !pattern.contains($0) }) else { return nil }

        switch s.technique {
        case .xyWing, .xyzWing, .wxyzWing, .wWing:
            guard let w = Wing(s, digit: z) else { return nil }
            var joins = chain(w.middle)
            for i in w.wings.indices { joins.append(Segment(w.anchor(i), w.wings[i])) }
            for c in w.middle + w.wings {
                for d in Mask.digits(notes[c]) {
                    if d == z {
                        if w.sources.contains(c) { tones[Candidate(c, d)] = .end }
                    } else if w.linkDigit == nil || d == w.linkDigit || w.wings.contains(c) {
                        tones[Candidate(c, d)] = .core
                    }
                }
            }
            self.init(digit: z, core: w.middle, ends: w.wings, joins: joins, arrows: arrows(w.sources), notes: tones)

        case .xWing, .swordfish, .jellyfish, .finnedXWing, .sashimiXWing, .finnedSwordfish, .sashimiSwordfish,
             .finnedJellyfish, .sashimiJellyfish:
            // Houses: the base lines, then as many cover lines (then a finned fish's box).
            let n = s.houses.count / 2
            guard n >= 2 else { return nil }
            let base = Array(s.houses[..<n]), cover = Array(s.houses[n..<(2 * n)])
            let corners = cells(.pattern), fins = cells(.fin)
            // Along each base line, its corners (and fins) joined.
            let joins = base.flatMap { h in chain((corners + fins).filter { Geometry.houseSets[h].contains($0) }) }
            // A corner rules out the rest of its cover line; a fin, every cell it sees.
            let byCover = arrows(corners) { c, t in cover.contains { Geometry.houseSets[$0].contains(c) && Geometry.houseSets[$0].contains(t) } }
            for c in corners + fins { tones[Candidate(c, z)] = .end }
            self.init(digit: z, core: corners, ends: fins, joins: joins, arrows: byCover + arrows(fins), notes: tones)

        case .skyscraper, .twoStringKite, .turbotFish:
            // a1 = a2 (strong), a2 - b1 (weak), b1 = b2 (strong): one of the ends a1, b2 holds z.
            guard s.highlights.count == 4 else { return nil }
            let (a1, a2, b1, b2) = (s.highlights[0].cell, s.highlights[1].cell, s.highlights[2].cell, s.highlights[3].cell)
            tones = [Candidate(a1, z): .end, Candidate(b2, z): .end, Candidate(a2, z): .core, Candidate(b1, z): .core]
            self.init(digit: z, core: [a2, b1], ends: [a1, b2],
                      joins: [Segment(a2, b1, weak: true), Segment(a1, a2), Segment(b1, b2)],
                      arrows: arrows([a1, b2]), notes: tones)

        case .pointing, .claiming, .nakedPair, .nakedTriple, .nakedQuad, .lockedPair, .lockedTriple:
            let core = cells(.pattern)
            for c in core {
                for d in Mask.digits(notes[c]) where s.highlights.contains(Highlight(c, d, .pattern)) {
                    tones[Candidate(c, d)] = d == z ? .end : .core
                }
            }
            self.init(digit: z, core: core, ends: [], joins: chain(core), arrows: arrows(core.filter(holds)), notes: tones)

        default:
            return nil
        }
        self.arrows = Self.merged(self.arrows)
        // Every target needs an arrow, or the drawing would leave one unexplained.
        guard targets.allSatisfy({ t in self.arrows.contains { $0.reaches.contains(t) } }) else { return nil }
    }

    /// One arrow where several would lie on top of each other along a row or column: an arrow that
    /// runs through another source is dropped (the nearer source covers it), and a source's arrows
    /// going the same way become one, to the farthest cell, passing the nearer ones.
    static func merged(_ arrows: [Segment]) -> [Segment] {
        func line(_ a: Int, _ b: Int) -> (Int, Int)? {
            if Geometry.rowOf[a] == Geometry.rowOf[b] { return (Geometry.rowOf[a], (Geometry.colOf[b] - Geometry.colOf[a]).signum()) }
            if Geometry.colOf[a] == Geometry.colOf[b] { return (9 + Geometry.colOf[a], (Geometry.rowOf[b] - Geometry.rowOf[a]).signum()) }
            return nil
        }
        func between(_ x: Int, _ a: Int, _ b: Int) -> Bool {
            guard let l = line(a, b), let m = line(a, x), l == m else { return false }
            return GuidedSolve.distance(a, x) < GuidedSolve.distance(a, b)
        }
        let sources = Set(arrows.map(\.from))
        let kept = arrows.filter { a in !sources.contains { $0 != a.from && between($0, a.from, a.to) } }
        var out: [Segment] = []
        for a in kept {
            guard let l = line(a.from, a.to),
                  let i = out.firstIndex(where: { $0.from == a.from && line($0.from, $0.to).map { $0 == l } == true }) else {
                out.append(a)
                continue
            }
            let farther = GuidedSolve.distance(a.from, a.to) > GuidedSolve.distance(out[i].from, out[i].to)
            let all = out[i].reaches + [a.to]
            let far = farther ? a.to : out[i].to
            out[i] = Segment(a.from, far, passes: all.filter { $0 != far }.sorted { GuidedSolve.distance(a.from, $0) < GuidedSolve.distance(a.from, $1) })
        }
        return out
    }

    /// The card's text for a wing, walking through what the drawing shows; nil for other shapes.
    static func text(_ s: Step, digit z: Int, notes: [DigitMask]) -> String? {
        Wing(s, digit: z)?.text(notes, targets: s.eliminations.filter { $0.digit == z }.map(\.cell))
    }
}

/// A wing (XY-, XYZ-, WXYZ- or W-Wing): its middle (the pivot, or a W-Wing's strong link), its
/// wings, and the cells one of which holds the digit.
struct Wing {
    var middle: [Int]
    var wings: [Int]
    var digit: Int
    var sources: [Int]
    /// A W-Wing's strong-link digit and house.
    var linkDigit: Int?
    var linkHouse: Int?

    init?(_ s: Step, digit z: Int) {
        func cells(_ role: Highlight.Role) -> [Int] {
            var out: [Int] = []
            for h in s.highlights where h.role == role && !out.contains(h.cell) { out.append(h.cell) }
            return out
        }
        digit = z
        switch s.technique {
        case .xyWing, .xyzWing:
            guard let p = cells(.pattern).first else { return nil }
            wings = cells(.secondary).filter { $0 != p }
            guard wings.count == 2 else { return nil }
            middle = [p]
            sources = wings + (s.technique == .xyzWing ? [p] : [])
        case .wxyzWing:
            // The pivot comes first: it sees the other three.
            let all = cells(.pattern)
            guard all.count == 4 else { return nil }
            middle = [all[0]]
            wings = Array(all.dropFirst())
            sources = cells(.secondary)
        case .wWing:
            let ends = cells(.pattern), link = cells(.secondary)
            guard ends.count == 2, link.count == 2, let l = s.highlights.first(where: { $0.role == .secondary })?.digit else { return nil }
            middle = link
            wings = ends
            sources = ends
            linkDigit = l
            linkHouse = s.houses.first
        default:
            return nil
        }
    }

    /// The middle cell wing `i` is joined to: the one at its own index if it sees it (a W-Wing's
    /// ends each see their own end of the link), else the first that does.
    func anchor(_ i: Int) -> Int {
        let w = wings[i]
        if i < middle.count, Geometry.sees(middle[i], w) { return middle[i] }
        return middle.first { Geometry.sees($0, w) } ?? middle[0]
    }

    func text(_ notes: [DigitMask], targets cells: [Int]) -> String {
        let name = Geometry.cellName, z = digit
        let targets = GuidedSolve.list(cells.map(name))
        let see = cells.count == 1 ? "sees" : "see"
        func or(_ ds: [Int]) -> String {
            let s = ds.map(String.init)
            return s.count < 3 ? s.joined(separator: " or ") : s.dropLast().joined(separator: ", ") + " or " + s.last!
        }
        if let s = linkDigit {
            let (x, y) = (wings[0], wings[1])
            let house = linkHouse.map { " in \(Geometry.houseName($0))" } ?? ""
            return "\(name(x)) and \(name(y)) are both \(or([s, z].sorted())). The \(s)\(house) is in \(name(middle[0])) or \(name(middle[1]))."
                + " If it's \(name(anchor(0))), \(name(x)) is \(z). If it's \(name(anchor(1))), \(name(y)) is \(z)."
                + " Either way one end is \(z), and \(targets) \(see) both."
        }
        let p = middle[0]
        let pd = Mask.digits(notes[p])
        if wings.count == 3 {
            let all = (wings + [p]).reduce(DigitMask(0)) { $0 | notes[$1] }
            return "\(name(p)) and its wings \(GuidedSolve.list(wings.map(name))) hold only \(or(Mask.digits(all))) between them."
                + " Any digit but \(z) can fill only one of the four cells, so one of them is \(z). \(targets) \(see) every \(z) there."
        }
        if sources.contains(p) {
            return "\(name(p)) is \(or(pd)). \(name(wings[0])) and \(name(wings[1])) each hold \(z) and one of the others,"
                + " so one of the three is \(z). \(targets) \(see) all three."
        }
        var lines = ["\(name(p)) is \(or(pd))."]
        for w in wings {
            guard let link = Mask.digits(notes[w]).first(where: { $0 != z && pd.contains($0) }) else { continue }
            lines.append("If it's \(link), \(name(w)) is \(z).")
        }
        lines.append("Either way one wing is \(z), and \(targets) \(see) both.")
        return lines.joined(separator: " ")
    }
}

/// A guided solve: the app walks the player through the puzzle the way a Snyder solver plays it,
/// and the player makes every entry (issue #14). The guide works in this order:
///
/// 1. **Fixes.** A wrong digit comes out, and a note the answer needs goes back in.
/// 2. **One digit at a time**, the most placed first. For that digit: every single it has (a box,
///    row or column with one spot left for it), then its marks (the digit noted in a box where it
///    has two spots, or three on one line). A box's marks rule the digit out of the rest of their
///    line, so they can open new singles of the same digit, which come next. A note of the digit
///    left in a single's house, in a cell the marks rule out, is crossed out before the single is
///    placed: the player sees that spot, so it's the move to make. A single of another
///    digit waits for that digit's turn, as it would for a player scanning one digit at a time.
///    Once a digit is done, the next is one with a single in the box a digit was last placed in,
///    else in the box before that, and so on; with none, the next most placed.
/// 3. **Round after round** of the digits, until a whole round finds nothing.
/// 4. **Full notes**, one digit at a time across the whole board.
/// 5. **Techniques**, in the full-notes order, as a hint finds them (`HintEngine`).
///
/// The guide reads the board as a Snyder player does (`HintEngine.snyderCandidates`): a digit
/// noted in a box can only be in its noted cells there, and noted cells all on one line rule it out
/// of the rest of that line. It counts only notes on the board, so the reasons for each move are
/// there for the player to see. Its state (the round, the notes being written) isn't part of the
/// board: a new guide reads a board as it finds it.
public struct GuidedSolve: Sendable {
    /// The digits of the current round, most placed first.
    public private(set) var round: [Int] = []
    /// The digit of the round being worked on (an index into `round`).
    public private(set) var position = 0
    /// Notes being written (a box's marks, a digit's full notes). Half of them on the board would
    /// read as marks they aren't, so they're finished before anything else is read.
    public private(set) var pending: GuideMove?
    /// The technique step being carried out: placements and removals take several gestures.
    private var step: Step?
    /// The boxes digits were last placed in, the latest first: the next digit is one with a single
    /// there, as a player looks around where they just played.
    public private(set) var recentBoxes: [Int] = []
    /// The digits as the guide last read them, to see where the player placed since.
    private var seen: [UInt8]?

    public init() {}

    /// The board the guide reads. `values`, `notes`, `ruledOut` and `everNoted` are the journal's.
    public struct Position: Sendable {
        public var values: [UInt8]
        public var notes: [DigitMask]
        public var ruledOut: [DigitMask]
        public var everNoted: [DigitMask]
        public var givens: CellSet
        public var solution: Grid
        public init(values: [UInt8], notes: [DigitMask], ruledOut: [DigitMask], everNoted: [DigitMask], givens: CellSet, solution: Grid) {
            self.values = values; self.notes = notes; self.ruledOut = ruledOut; self.everNoted = everNoted
            self.givens = givens; self.solution = solution
        }
    }

    /// The next move, or nil when the puzzle is solved. `solver` and `level` are the hint's: they
    /// find the techniques once every candidate is noted.
    public mutating func next(_ p: Position, solver: HumanSolver = HumanSolver(method: .fullNotes), level: Level = .beginner1) -> GuideMove? {
        let values = p.values, notes = p.notes
        guard values.contains(0) else { pending = nil; step = nil; return nil }
        if let old = seen {
            for c in 0..<81 where old[c] == 0 && values[c] != 0 {
                let box = Geometry.boxOf[c]
                recentBoxes.removeAll { $0 == box }
                recentBoxes.insert(box, at: 0)
            }
        }
        seen = values

        // 1. Fixes: a wrong digit, then the notes being written or taken out (a move's cells are
        //    finished before the board is read again), then a needed note that's gone.
        if let c = (0..<81).first(where: { values[$0] != 0 && Int(values[$0]) != p.solution[$0] }) {
            let d = Int(values[c])
            return GuideMove(.clear, .fix, digit: d, cells: [c], text: "\(Geometry.cellName(c)) isn't \(d). Take it out.")
        }
        if var m = pending {
            let bit = Mask.bit(m.digit)
            m.cells = m.cells.filter { c in
                guard values[c] == 0 else { return false }
                return m.kind == .addNotes
                    ? notes[c] & bit == 0 && BoardRules.candidates(at: c, values) & bit != 0
                    : notes[c] & bit != 0 && p.solution[c] != m.digit
            }
            if !m.cells.isEmpty { pending = m; return m }
            pending = nil
        }
        if let m = Self.missingAnswer(p) { return m }

        // The technique being carried out, until it's done.
        if let s = step, let rest = s.unfinished(values: values, notes: notes) {
            step = rest
            if let m = Self.move(for: rest, notes: notes) { return remember(m) }
        }
        step = nil

        let cand = Self.candidates(values: values, notes: notes, ruledOut: p.ruledOut)

        // 2–3. One digit at a time, round after round. Each next digit is one with a single where
        //     the last digits went, if there's one (`prefer`).
        if round.isEmpty || position >= round.count { newRound(values); prefer(0, p, cand) }
        if let m = Self.work(round[position], p, cand) { return remember(m) }
        for i in (position + 1)..<round.count {
            prefer(i, p, cand)
            if let m = Self.work(round[i], p, cand) { position = i; return remember(m) }
        }
        newRound(values)
        for i in round.indices {
            prefer(i, p, cand)
            if let m = Self.work(round[i], p, cand) { position = i; return remember(m) }
        }

        // 4. Full notes, one digit at a time.
        for d in Self.order(values) {
            let cells = (0..<81).filter { values[$0] == 0 && cand[$0] & Mask.bit(d) != 0 && notes[$0] & Mask.bit(d) == 0 }
            guard !cells.isEmpty else { continue }
            let text = "Singles and pairs are done. Note every spot left for \(d)."
            return remember(GuideMove(.addNotes, .fullNotes, digit: d, cells: cells, text: text))
        }

        // 5. Techniques, as the hint finds them.
        let hint = HintEngine.hint(values: values, notes: notes, everNoted: p.everNoted, ruledOut: p.ruledOut, givens: p.givens,
                                   solution: p.solution, solver: solver, method: .fullNotes, level: level)
        switch hint {
        case .solved, .wrongValues:
            return nil
        case .step(let s, _):
            step = s
            return Self.move(for: s, notes: notes).map { remember($0) }
        case .missingCandidates(let cs):
            let d = cs[0].digit
            let cells = cs.filter { $0.digit == d }.map(\.cell)
            return GuideMove(.addNotes, .fix, digit: d, cells: cells,
                             text: "\(d) can still go in \(Self.list(cells.map(Geometry.cellName))). Put the note back.")
        case .unfinishedNotes(let u):
            let d = u.additions[0].digit
            return GuideMove(.addNotes, .fix, digit: d, cells: u.additions.filter { $0.digit == d }.map(\.cell),
                             text: u.hintText(.answer), houses: [u.box])
        case .clashingNotes(let c):
            let d = c.note.digit
            let cells = c.notes.filter { $0.digit == d }.map(\.cell)
            return GuideMove(.removeNotes, .fix, digit: d, cells: cells, text: c.hintText(.answer),
                             rays: Self.clashRays(d, cells, values))
        }
    }

    /// For notes of `d` that clash with a placed `d`: a ray from each placed copy across the notes it sees.
    static func clashRays(_ d: Int, _ cells: [Int], _ values: [UInt8]) -> [GuideRay] {
        var rays: [GuideRay] = []
        for x in cells {
            guard let h = Geometry.housesOfCell[x].first(where: { h in Geometry.houses[h].contains { values[$0] == UInt8(d) } }),
                  let c = Geometry.houses[h].first(where: { values[$0] == UInt8(d) }) else { continue }
            let line = h < 18 ? h : nil
            if let i = rays.firstIndex(where: { $0.from == [c] && $0.line == line }) {
                rays[i].crossed.append(x)
            } else {
                rays.append(GuideRay(from: [c], line: line, crossed: [x]))
            }
        }
        return rays
    }

    /// Notes are written or taken out in full before the board is read again (`pending`).
    private mutating func remember(_ m: GuideMove) -> GuideMove {
        if m.isNotes { pending = m }
        return m
    }

    /// Brings forward to `round[i]` the first digit left in the round with a single in the box
    /// played in last, else the one before, and so on. With none, the round's order stands.
    private mutating func prefer(_ i: Int, _ p: Position, _ cand: [DigitMask]) {
        let rest = round[i...].map { ($0, Self.singleCells($0, p.values, cand)) }
        for box in recentBoxes {
            guard let d = rest.first(where: { $0.1.contains { Geometry.boxOf[$0] == box } })?.0 else { continue }
            round.remove(at: round.firstIndex(of: d)!)
            round.insert(d, at: i)
            return
        }
    }

    /// The cells where `d` is a single: the only spot left in some box, row or column.
    static func singleCells(_ d: Int, _ values: [UInt8], _ cand: [DigitMask]) -> Set<Int> {
        var out = Set<Int>()
        for h in 0..<27 where !placed(d, in: h, values) {
            let s = spots(d, h, values, cand)
            if s.count == 1 { out.insert(s[0]) }
        }
        return out
    }

    private mutating func newRound(_ values: [UInt8]) {
        round = Self.order(values)
        position = 0
    }

    /// The digits not yet all placed, the most placed first (the lower digit on a tie).
    static func order(_ values: [UInt8]) -> [Int] {
        var placed = [Int](repeating: 0, count: 10)
        for v in values where v != 0 { placed[Int(v)] += 1 }
        return (1...9).filter { placed[$0] < 9 }.sorted { (placed[$0], -$0) > (placed[$1], -$1) }
    }

    // MARK: Reading the board

    /// What each cell can hold, read the Snyder way: the board, less what the player ruled out, less
    /// what box marks and locks rule out (`HintEngine.snyderCandidates`), less what marks on one
    /// line rule out of the rest of the line. A box's notes of a digit that are all on one row or
    /// column put the box's copy on that line, so no other cell of the line can hold it.
    public static func candidates(values: [UInt8], notes: [DigitMask], ruledOut: [DigitMask]) -> [DigitMask] {
        var cand = HintEngine.snyderCandidates(values: values, notes: notes, ruledOut: ruledOut)
        // A subset written in a row or column isn't a box's marks.
        let notes = HintEngine.markNotes(values: values, notes: notes,
                                         subsets: HintEngine.notedSubsets(values: values, notes: notes), ruledOut: ruledOut)
        var changed = true
        while changed {
            changed = false
            for box in 0..<9 {
                for d in 1...9 {
                    let bit = Mask.bit(d)
                    let marks = Geometry.houses[18 + box].filter { values[$0] == 0 && notes[$0] & bit != 0 && cand[$0] & bit != 0 }
                    guard marks.count >= 2 else { continue }
                    for line in aligned(marks) {
                        for x in Geometry.houses[line] where Geometry.boxOf[x] != box && cand[x] & bit != 0 {
                            cand[x] &= ~bit
                            changed = true
                        }
                    }
                }
            }
        }
        return cand
    }

    /// The row and column (house indexes) every one of `cells` is on, if any.
    static func aligned(_ cells: [Int]) -> [Int] {
        guard let f = cells.first else { return [] }
        var lines: [Int] = []
        if cells.allSatisfy({ Geometry.rowOf[$0] == Geometry.rowOf[f] }) { lines.append(Geometry.rowOf[f]) }
        if cells.allSatisfy({ Geometry.colOf[$0] == Geometry.colOf[f] }) { lines.append(9 + Geometry.colOf[f]) }
        return lines
    }

    /// Where `d` can go in house `h` (empty cells only).
    static func spots(_ d: Int, _ h: Int, _ values: [UInt8], _ cand: [DigitMask]) -> [Int] {
        Geometry.houses[h].filter { values[$0] == 0 && cand[$0] & Mask.bit(d) != 0 }
    }

    static func placed(_ d: Int, in h: Int, _ values: [UInt8]) -> Bool {
        Geometry.houses[h].contains { values[$0] == UInt8(d) }
    }

    /// A note the answer needs that the board lacks: one the player took out, or a box's marks
    /// that leave out where the digit really goes.
    static func missingAnswer(_ p: Position) -> GuideMove? {
        var missing = HintEngine.snyderMissing(values: p.values, notes: p.notes, ruledOut: p.ruledOut, solution: p.solution)
        for c in 0..<81 where p.values[c] == 0 {
            let bit = Mask.bit(p.solution[c])
            if p.ruledOut[c] & bit != 0 && p.notes[c] & bit == 0 { missing.append(Candidate(c, p.solution[c])) }
        }
        guard let first = missing.first else { return nil }
        let d = first.digit
        let cells = Array(Set(missing.filter { $0.digit == d }.map(\.cell))).sorted()
        return GuideMove(.addNotes, .fix, digit: d, cells: cells,
                         text: "\(d) can still go in \(list(cells.map(Geometry.cellName))). Note it there.")
    }

    // MARK: One digit's work

    /// The next thing to do for digit `d`: a single, else a box's marks to write or tidy.
    static func work(_ d: Int, _ p: Position, _ cand: [DigitMask]) -> GuideMove? {
        if let s = single(d, p, cand) { return staleInHouse(of: s, p, cand) ?? s }
        return marks(d, p, cand)
    }

    /// Notes of a single's digit still in its house, in cells it can no longer go: the player sees
    /// those spots, so crossing them out comes first, and the single is then plain to see.
    static func staleInHouse(of s: GuideMove, _ p: Position, _ cand: [DigitMask]) -> GuideMove? {
        let d = s.digit, bit = Mask.bit(d)
        guard let h = s.houses.first, let target = s.cells.first else { return nil }
        let stale = Geometry.houses[h].filter {
            $0 != target && p.values[$0] == 0 && p.notes[$0] & bit != 0 && cand[$0] & bit == 0
        }
        guard let first = stale.first else { return nil }
        let why = Reasons(d, p, cand, [first], in: nil)
        let same = stale.filter { Reasons(d, p, cand, [$0], in: nil).reasons == why.reasons }
        let text = "\(d) can't go in \(list(same.map(Geometry.cellName))) any more." + why.text
        let rays = Reasons(d, p, cand, same, in: nil).rays
        return GuideMove(.removeNotes, .pair, digit: d, cells: same, text: text,
                         houses: [18 + Geometry.boxOf[first]], rays: rays)
    }

    /// A box, row or column where `d` has one spot left. Boxes first, as a player scans them.
    static func single(_ d: Int, _ p: Position, _ cand: [DigitMask]) -> GuideMove? {
        for h in Array(18..<27) + Array(0..<18) where !placed(d, in: h, p.values) {
            let s = spots(d, h, p.values, cand)
            guard s.count == 1, let c = s.first else { continue }
            let others = Geometry.houses[h].filter { $0 != c && p.values[$0] == 0 }
            let why = Reasons(d, p, cand, others, in: h)
            let text = "\(Geometry.cellName(c)) is the only spot left for \(d) in \(Geometry.houseName(h))." + why.text
            return GuideMove(.place, .single, digit: d, cells: [c], text: text, houses: [h], rays: why.rays)
        }
        return nil
    }

    /// A box where `d`'s notes don't match its spots: two spots (or three on one line) and no
    /// notes yet, or notes in cells it can no longer go. Every box is read on its own first, as a
    /// player scans boxes; only then a row or column whose spots all fall in one box. Box marks
    /// found first rule out more, so a box read later can often be explained from the box alone.
    static func marks(_ d: Int, _ p: Position, _ cand: [DigitMask]) -> GuideMove? {
        let bit = Mask.bit(d)
        let open = (18..<27).filter { !placed(d, in: $0, p.values) }
        func noted(_ box: Int) -> [Int] { Geometry.houses[box].filter { p.values[$0] == 0 && p.notes[$0] & bit != 0 } }
        for box in open {
            let s = spots(d, box, p.values, cand)
            let noted = noted(box)
            if noted.isEmpty {
                let lines = aligned(s)
                guard s.count == 2 || (s.count == 3 && !lines.isEmpty) else { continue }
                let others = Geometry.houses[box].filter { !s.contains($0) && p.values[$0] == 0 }
                let why = Reasons(d, p, cand, others, in: box)
                let line = s.count == 3 ? ", all in \(Geometry.houseName(lines[0]))" : ""
                let text = "\(d) has \(s.count == 2 ? "two" : "three") spots left in \(Geometry.houseName(box))\(line)." + why.text
                return GuideMove(.addNotes, .pair, digit: d, cells: s, text: text, houses: [box], rays: why.rays)
            }
            let stale = noted.filter { !s.contains($0) }
            guard let first = stale.first else { continue }
            // One reason per move: the cells it covers share it.
            let why = Reasons(d, p, cand, [first], in: nil)
            let same = stale.filter { Reasons(d, p, cand, [$0], in: nil).reasons == why.reasons }
            let text = "\(d) can't go in \(list(same.map(Geometry.cellName))) any more." + why.text
            let rays = Reasons(d, p, cand, same, in: nil).rays
            return GuideMove(.removeNotes, .pair, digit: d, cells: same, text: text, houses: [box], rays: rays)
        }
        // A row or column whose spots for d are all in one unnoted box (two or three of them): the
        // box's d is one of them, so they're its marks.
        for box in open where noted(box).isEmpty {
            let s = spots(d, box, p.values, cand)
            let crossing = Set(s.map { Geometry.rowOf[$0] }).union(s.map { 9 + Geometry.colOf[$0] })
            for line in crossing.sorted() where !placed(d, in: line, p.values) {
                let ls = spots(d, line, p.values, cand)
                guard (2...3).contains(ls.count), ls.allSatisfy({ 18 + Geometry.boxOf[$0] == box }) else { continue }
                let others = Geometry.houses[line].filter { !ls.contains($0) && p.values[$0] == 0 }
                let why = Reasons(d, p, cand, others, in: line)
                let n = ls.count == 2 ? "two" : "three"
                let text = "\(d) has \(n) spots left in \(Geometry.houseName(line)), all in \(Geometry.houseName(box))."
                    + " So \(Geometry.houseName(box))'s \(d) is one of them." + why.text
                return GuideMove(.addNotes, .pair, digit: d, cells: ls, text: text, houses: [line, box], rays: why.rays)
            }
        }
        return nil
    }

    // MARK: Techniques

    /// The next part of a technique step: a placement, else the removals of one digit.
    static func move(for s: Step, notes: [DigitMask]) -> GuideMove? {
        let text = s.explanation
        if let pl = s.placements.first {
            return GuideMove(.place, .technique, digit: pl.digit, cells: [pl.cell], technique: s.technique, text: text,
                             highlights: s.highlights, houses: s.houses, links: s.links)
        }
        let removable = s.eliminations.filter { notes[$0.cell] & Mask.bit($0.digit) != 0 }
        guard let first = removable.first else { return nil }
        let cells = removable.filter { $0.digit == first.digit }.map(\.cell)
        if let shape = GuideShape(s, digit: first.digit, notes: notes) {
            // Drawn as its shape (a wing's text walks through it): no highlights or links.
            let text = GuideShape.text(s, digit: first.digit, notes: notes) ?? text
            return GuideMove(.removeNotes, .technique, digit: first.digit, cells: cells, technique: s.technique,
                             text: text, houses: s.houses, shape: shape)
        }
        return GuideMove(.removeNotes, .technique, digit: first.digit, cells: cells, technique: s.technique, text: text,
                         highlights: s.highlights, houses: s.houses, links: s.links)
    }

    static func list(_ items: [String]) -> String {
        items.count < 3 ? items.joined(separator: " and ") : items.dropLast().joined(separator: ", ") + ", and " + items.last!
    }

    // MARK: Gestures

    /// A move's gestures once some of its cells are done: each path loses the done cells at its
    /// ends (a stroke must start on a cell it changes) and keeps the ones it passes through.
    public static func trim(_ gestures: [[Int]], to cells: [Int]) -> [[Int]] {
        let left = Set(cells)
        return gestures.compactMap { path in
            guard let a = path.firstIndex(where: left.contains), let b = path.lastIndex(where: left.contains) else { return nil }
            return Array(path[a...b])
        }
    }

    /// How to carry out `move` the way a player would: one tap for a digit, and for notes, drags,
    /// each a list of the cells it passes through in order (a one-cell drag is a tap). A drag
    /// changes every cell it crosses, so it joins two cells only when the straight line between
    /// them crosses no other cell the drag would change: an empty cell without the note when
    /// adding (unless a placed digit rules it out and `skipsClashes` skips those), or with the note
    /// when removing. Without `drags`, every cell is a tap.
    public static func gestures(_ move: GuideMove, values: [UInt8], notes: [DigitMask], skipsClashes: Bool, drags: Bool = true) -> [[Int]] {
        guard move.isNotes, drags else { return move.cells.map { [$0] } }
        let bit = Mask.bit(move.digit)
        let adding = move.kind == .addNotes
        let targets = Set(move.cells)
        func harmless(_ x: Int) -> Bool {
            if targets.contains(x) || values[x] != 0 { return true }
            if adding { return notes[x] & bit != 0 || (skipsClashes && BoardRules.candidates(at: x, values) & bit == 0) }
            return notes[x] & bit == 0
        }
        var left = move.cells
        var out: [[Int]] = []
        while !left.isEmpty {
            var path = [left.removeFirst()]
            while true {
                let from = path.last!
                let next = left.filter { to in crossed(from, to).allSatisfy(harmless) }
                    .min { distance(from, $0) < distance(from, $1) }
                guard let to = next else { break }
                // Targets the line crosses on the way are done too.
                let crossing = crossed(from, to)
                left.removeAll { crossing.contains($0) }
                path.append(to)
            }
            out.append(path)
        }
        return out
    }

    public static func distance(_ a: Int, _ b: Int) -> Double {
        hypot(Double(Geometry.rowOf[a] - Geometry.rowOf[b]), Double(Geometry.colOf[a] - Geometry.colOf[b]))
    }

    /// Every cell a finger drawing a straight line from the center of `a` to the center of `b`
    /// touches, with a fifth of a cell's wobble either side.
    public static func crossed(_ a: Int, _ b: Int) -> Set<Int> {
        let ax = Double(Geometry.colOf[a]) + 0.5, ay = Double(Geometry.rowOf[a]) + 0.5
        let bx = Double(Geometry.colOf[b]) + 0.5, by = Double(Geometry.rowOf[b]) + 0.5
        let n = max(1, Int((hypot(bx - ax, by - ay) * 16).rounded(.up)))
        let w = 0.2
        var out = Set<Int>()
        for i in 0...n {
            let t = Double(i) / Double(n)
            let x = ax + (bx - ax) * t, y = ay + (by - ay) * t
            for (dx, dy) in [(0.0, 0.0), (w, 0), (-w, 0), (0, w), (0, -w)] {
                let col = Int((x + dx).rounded(.down)), row = Int((y + dy).rounded(.down))
                if (0..<9).contains(col), (0..<9).contains(row) { out.insert(row * 9 + col) }
            }
        }
        return out
    }
}

/// Why `d` can't go in some cells, as a Snyder player sees it: a placed copy in the cell's row,
/// column or box, a box's marks elsewhere, marks on one line in another box, a lock, or the
/// player's own elimination. Turned into the rays to draw and a sentence for each reason
/// the board doesn't show by itself.
struct Reasons {
    enum Reason: Hashable {
        case placed(cell: Int, house: Int)
        case boxMarks(box: Int)
        case lineMarks(box: Int, line: Int)
        case lock(cells: [Int], digits: [Int])
        /// A subset written in a row or column holds the line's copy of the digit, in `cells`.
        case lineSubset(line: Int, cells: [Int])
        case ruledOut
    }

    let reasons: [Reason]
    /// One per reason, across the cells it covers.
    let rays: [GuideRay]
    let text: String

    /// `house`: the house being scanned, whose own copy of `d` isn't a reason.
    init(_ d: Int, _ p: GuidedSolve.Position, _ cand: [DigitMask], _ cells: [Int], in house: Int?) {
        var found: [Reason] = []
        var covers: [Reason: [Int]] = [:]
        // Box marks are read without the subsets written in a row or column (`HintEngine.markNotes`).
        let subsets = HintEngine.notedSubsets(values: p.values, notes: p.notes)
        let written = p.notes
        var p = p
        p.notes = HintEngine.markNotes(values: p.values, notes: p.notes, subsets: subsets, ruledOut: p.ruledOut)
        for x in cells {
            guard let r = Self.reason(d, x, p, cand, subsets: subsets, written: written, skipping: house) else { continue }
            if covers[r] == nil { found.append(r) }
            covers[r, default: []].append(x)
        }
        reasons = found
        var rs: [GuideRay] = []
        var sentences: [String] = []
        let bit = Mask.bit(d)
        func marked(_ box: Int) -> [Int] {
            Geometry.houses[18 + box].filter { p.values[$0] == 0 && p.notes[$0] & bit != 0 && cand[$0] & bit != 0 }
        }
        for r in found {
            switch r {
            case .placed(let c, let h):
                rs.append(GuideRay(from: [c], line: h < 18 ? h : nil, crossed: covers[r] ?? []))
                if cells.count == 1 && house == nil {
                    sentences.append("\(Self.capitalized(Geometry.houseName(h))) already has a \(d) in \(Geometry.cellName(c)).")
                }
            case .boxMarks(let box):
                rs.append(GuideRay(from: marked(box), line: nil, crossed: covers[r] ?? []))
                sentences.append("The \(d) in box \(box + 1) is in one of its noted cells.")
            case .lineMarks(let box, let line):
                rs.append(GuideRay(from: marked(box).filter { Geometry.houseSets[line].contains($0) }, line: line, crossed: covers[r] ?? []))
                sentences.append("The \(d)s noted in box \(box + 1) are all in \(Geometry.houseName(line)).")
            case .lock(let lc, let digits):
                rs.append(GuideRay(from: lc, line: nil, crossed: covers[r] ?? [], digits: digits))
                sentences.append("\(GuidedSolve.list(lc.map(Geometry.cellName))) hold \(GuidedSolve.list(digits.map(String.init))).")
            case .lineSubset(let line, let sc):
                // Along the line, unless a crossed cell sits between the subset's cells.
                let crossed = covers[r] ?? []
                let index: (Int) -> Int = { line < 9 ? $0 % 9 : $0 / 9 }
                let lo = sc.map(index).min()!, hi = sc.map(index).max()!
                let outside = crossed.allSatisfy { index($0) < lo || index($0) > hi }
                rs.append(GuideRay(from: sc, line: outside ? line : nil, crossed: crossed))
                sentences.append("\(Self.capitalized(Geometry.houseName(line)))'s \(d) is in \(PairSingle.or(sc.map(Geometry.cellName))).")
            case .ruledOut:
                rs.append(GuideRay(from: [], line: nil, crossed: covers[r] ?? []))
            }
        }
        rays = rs
        text = sentences.isEmpty ? "" : " " + sentences.prefix(2).joined(separator: " ")
    }

    static func capitalized(_ s: String) -> String { s.prefix(1).uppercased() + s.dropFirst() }

    /// `p.notes` are the box marks; `subsets` are the subsets the player wrote, in `written`.
    static func reason(_ d: Int, _ x: Int, _ p: GuidedSolve.Position, _ cand: [DigitMask],
                       subsets: [HintEngine.NotedSubset], written: [DigitMask], skipping house: Int?) -> Reason? {
        let bit = Mask.bit(d)
        for h in Geometry.housesOfCell[x] where h != house {
            if let c = Geometry.houses[h].first(where: { p.values[$0] == UInt8(d) }) { return .placed(cell: c, house: h) }
        }
        let box = Geometry.boxOf[x]
        let own = Geometry.houses[18 + box].filter { p.values[$0] == 0 && p.notes[$0] & bit != 0 }
        if !own.isEmpty && !own.contains(x) { return .boxMarks(box: box) }
        for b in 0..<9 where b != box {
            let marks = Geometry.houses[18 + b].filter { p.values[$0] == 0 && p.notes[$0] & bit != 0 && cand[$0] & bit != 0 }
            guard marks.count >= 2 else { continue }
            for line in GuidedSolve.aligned(marks) where Geometry.houseSets[line].contains(x) {
                return .lineMarks(box: b, line: line)
            }
        }
        // A lock: a subset of other digits the player wrote, in a box or a line, x one of its cells.
        if let sub = subsets.first(where: { $0.cells.contains(x) && $0.digits & bit == 0 }) {
            return .lock(cells: sub.cells, digits: Mask.digits(sub.digits))
        }
        // A subset written in a row or column of x holding the line's copy of d.
        if let sub = subsets.first(where: { $0.house < 18 && $0.house != house && $0.digits & bit != 0
                                            && Geometry.houseSets[$0.house].contains(x) && !$0.cells.contains(x) }) {
            return .lineSubset(line: sub.house, cells: sub.cells.filter { written[$0] & bit != 0 })
        }
        // Last: the player took it out themselves, for a reason the board no longer shows.
        if p.ruledOut[x] & bit != 0 { return .ruledOut }
        return nil
    }
}
