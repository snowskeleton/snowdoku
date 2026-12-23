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
        let targets = UnfinishedNotes.list(cells.map(name))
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
            return "\(name(p)) and its wings \(UnfinishedNotes.list(wings.map(name))) hold only \(or(Mask.digits(all))) between them."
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

extension GuideShape {
    /// The shape of the whole step: one shape per digit it takes out (a pair removes two), laid
    /// over each other. Nil unless every digit has one, so no removal goes unexplained.
    static func all(_ s: Step, notes: [DigitMask]) -> GuideShape? {
        var digits: [Int] = []
        for e in s.eliminations where !digits.contains(e.digit) { digits.append(e.digit) }
        let shapes = digits.compactMap { GuideShape(s, digit: $0, notes: notes) }
        guard var out = shapes.first, shapes.count == digits.count else { return nil }
        for sh in shapes.dropFirst() {
            for c in sh.core where !out.core.contains(c) { out.core.append(c) }
            for c in sh.ends where !out.ends.contains(c) && !out.core.contains(c) { out.ends.append(c) }
            for j in sh.joins where !out.joins.contains(j) { out.joins.append(j) }
            for a in sh.arrows where !out.arrows.contains(a) { out.arrows.append(a) }
            // A note is the end color if any digit's shape has it so: it's one that gets removed elsewhere.
            out.notes.merge(sh.notes) { a, b in a == .end || b == .end ? .end : .core }
        }
        return out
    }

    /// The pattern alone, without its arrows: a hint's pattern stage, before it shows the move.
    public var withoutArrows: GuideShape {
        var s = self
        s.arrows = []
        return s
    }
}
