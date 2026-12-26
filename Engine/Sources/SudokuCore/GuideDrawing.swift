/// One reason a guided move's digit can't go in some cells, drawn as a line from what causes it
/// across the cells it rules out.
public struct GuideRay: Sendable, Equatable {
    /// The cause: a placed copy of the digit, or the cells holding a box's marks or a lock. Empty when
    /// the player ruled the cells out themselves.
    public var from: [Int]
    /// The notes in `from` that are the cause: the pattern whole, and only what each cell has of it. None
    /// for a placed digit.
    public var notes: [Candidate]
    /// The row or column (0–17) the line runs along, from `from` across `crossed`. Nil
    /// when the cause sees the cells through their box: they're crossed off with no line.
    public var line: Int?
    /// The cells it rules out. They can lie between `from`'s, or be among them (what a subset's own cells can't hold).
    public var crossed: [Int]

    public init(from: [Int], notes: [Candidate] = [], line: Int?, crossed: [Int] = []) {
        self.from = from; self.notes = notes; self.line = line; self.crossed = crossed
    }
}

/// The drawing for a technique's step, so hints, tutorials and the guide draw a move the same way: a
/// single's or hidden subset's reasons as rays that cross cells off (`GuideRay`), or the
/// technique's shape (`GuideShape`), with arrows to every note it takes out.
public struct GuideDrawing: Sendable, Equatable {
    public var rays: [GuideRay] = []
    public var shape: GuideShape?

    /// Nil when there's nothing to draw: a naked single or full house (nothing to cross off), or a
    /// technique without a shape. A cell with notes is read as holding only those, as `HintEngine` reads it.
    public init?(_ s: Step, values: [UInt8], notes: [DigitMask]) {
        switch s.technique {
        case .hiddenSingleBox, .hiddenSingleLine, .pairSingleBox, .pairSingleLine, .hiddenPair, .hiddenTriple, .hiddenQuad:
            // Why each digit is kept out of the house's other cells. A Pair Single leans on marks the
            // player may not have written, so they're read as if they were.
            guard let h = s.houses.first else { return nil }
            var marks = [DigitMask](repeating: 0, count: 81)
            for x in s.highlights where x.role == .secondary { marks[x.cell] |= Mask.bit(x.digit) }
            let pattern = s.highlights.filter { $0.role == .pattern }
            let others = Geometry.houses[h].filter { c in values[c] == 0 && !pattern.contains { $0.cell == c } }
            let out = Set(pattern.map(\.digit)).sorted().flatMap { cands(others, $0) }
            let reading = BoardReading(values: values, notes: marks, ruledOut: notes.map { $0 == 0 ? 0 : ~$0 })
            // Every other cell must be explained, or the drawing would leave a spot open.
            guard !out.isEmpty, out.allSatisfy({ reading.reason($0) != nil }) else { return nil }
            rays = reading.rays(out)
        default:
            guard s.placements.isEmpty, let shape = GuideShape.all(s, notes: notes) else { return nil }
            self.shape = shape
        }
    }
}
