/// Guided mode's drawing for any step, so hints and tutorials can draw a move the way the guide
/// does: a single's reasons as rays that cross cells off (`GuideRay`), or a technique's shape
/// (`GuideShape`), with arrows to every note it takes out.
public struct GuideDrawing: Sendable, Equatable {
    /// The digit the rays are about (a single's digit; a shape's first removed digit).
    public var digit: Int
    public var rays: [GuideRay]
    public var shape: GuideShape?

    /// The drawing for step `s` on the board as it is, or nil when the guide has none for it: a
    /// naked single or full house (nothing to cross off), or a technique without a shape.
    public init?(_ s: Step, values: [UInt8], notes: [DigitMask], ruledOut: [DigitMask]) {
        switch s.technique {
        case .hiddenSingleBox, .hiddenSingleLine, .pairSingleBox, .pairSingleLine:
            guard let pl = s.placements.first, let h = s.houses.first else { return nil }
            let p = GuidedSolve.Position(values: values, notes: notes, ruledOut: ruledOut,
                                         everNoted: notes, givens: CellSet(), solution: Grid(cells: values))
            let cand = GuidedSolve.candidates(values: values, notes: notes, ruledOut: ruledOut)
            let others = Geometry.houses[h].filter { $0 != pl.cell && values[$0] == 0 }
            var rays = Reasons(pl.digit, p, cand, others, in: h).rays.filter { !$0.from.isEmpty }
            // A Pair Single's own marks and locks (its secondary highlights), for the spots the
            // board's notes don't explain: a player who hasn't noted them yet still sees why.
            var left = others.filter { x in !rays.contains { $0.crossed.contains(x) } }
            let secondary = s.highlights.filter { $0.role == .secondary }
            func byBox(_ hs: [Highlight]) -> [(cells: [Int], digits: [Int])] {
                var out: [Int: (cells: [Int], digits: [Int])] = [:]
                for hl in hs {
                    let b = Geometry.boxOf[hl.cell]
                    var g = out[b] ?? ([], [])
                    if !g.cells.contains(hl.cell) { g.cells.append(hl.cell) }
                    if !g.digits.contains(hl.digit) { g.digits.append(hl.digit) }
                    out[b] = g
                }
                return out.keys.sorted().map { out[$0]! }
            }
            for mark in byBox(secondary.filter { $0.digit == pl.digit }) where mark.cells.count >= 2 {
                for line in GuidedSolve.aligned(mark.cells) {
                    let crossed = left.filter { Geometry.houseSets[line].contains($0) && Geometry.boxOf[$0] != Geometry.boxOf[mark.cells[0]] }
                    guard !crossed.isEmpty else { continue }
                    rays.append(GuideRay(from: mark.cells, line: line, crossed: crossed))
                    left.removeAll { crossed.contains($0) }
                }
            }
            // Locks: the cells sharing the same two digits, in one box or across two on a line.
            var lockCells: [[Int]: [Int]] = [:]
            for hl in secondary where hl.digit != pl.digit {
                let ds = secondary.filter { $0.cell == hl.cell && $0.digit != pl.digit }.map(\.digit).sorted()
                if !(lockCells[ds] ?? []).contains(hl.cell) { lockCells[ds, default: []].append(hl.cell) }
            }
            let locks = lockCells.keys.sorted { $0.lexicographicallyPrecedes($1) }.map { (cells: lockCells[$0]!, digits: $0) }
            for lock in locks where lock.digits.count == 2 {
                let crossed = left.filter { lock.cells.contains($0) }
                guard !crossed.isEmpty else { continue }
                rays.append(GuideRay(from: lock.cells, line: nil, crossed: crossed, digits: lock.digits.sorted()))
                left.removeAll { crossed.contains($0) }
            }
            guard !rays.isEmpty else { return nil }
            self.init(digit: pl.digit, rays: rays, shape: nil)
        case .hiddenPair, .hiddenTriple, .hiddenQuad:
            // Why each digit of the subset is kept out of the house's other cells: the rays of
            // every digit in turn, the way a player without full notes finds the subset.
            guard let h = s.houses.first else { return nil }
            let cells = Set(s.highlights.filter { $0.role == .pattern }.map(\.cell))
            var digits: [Int] = []
            for hl in s.highlights where hl.role == .pattern && !digits.contains(hl.digit) { digits.append(hl.digit) }
            let p = GuidedSolve.Position(values: values, notes: notes, ruledOut: ruledOut,
                                         everNoted: notes, givens: CellSet(), solution: Grid(cells: values))
            let cand = GuidedSolve.candidates(values: values, notes: notes, ruledOut: ruledOut)
            let others = Geometry.houses[h].filter { !cells.contains($0) && values[$0] == 0 }
            var rays: [GuideRay] = []
            for d in digits.sorted() {
                let reasons = Reasons(d, p, cand, others, in: h)
                // Every other cell must be explained, or the drawing would leave a spot open.
                let crossed = Set(reasons.rays.flatMap(\.crossed))
                guard others.allSatisfy(crossed.contains) else { return nil }
                rays += reasons.rays.map { r in
                    var r = r
                    if r.digits.isEmpty { r.digits = [d] }
                    return r
                }
            }
            guard !rays.isEmpty else { return nil }
            self.init(digit: digits.min() ?? 0, rays: rays, shape: nil)
        default:
            guard s.placements.isEmpty, let shape = GuideShape.all(s, notes: notes) else { return nil }
            self.init(digit: shape.digit, rays: [], shape: shape)
        }
    }

    init(digit: Int, rays: [GuideRay], shape: GuideShape?) {
        self.digit = digit; self.rays = rays; self.shape = shape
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
