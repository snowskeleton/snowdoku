/// One thing for the player to do next: what to write or cross out, and why. The guide shows it
/// whole, one digit at a time; a hint reveals it in stages (`hintText`). Finishing it always
/// changes the board the player sees.
public struct GuideMove: Sendable, Equatable {
    public enum Kind: Sendable, Equatable {
        /// Place each digit in its cell.
        case place
        /// Write each note.
        case addNotes
        /// Cross out each note, all of them on the board.
        case removeNotes
        /// The cell holds this digit, which is wrong: enter it again to take it out.
        case clear
    }

    public var kind: Kind
    /// What's still to do, in order: all of one digit, then the next, as the guide shows them.
    public var items: [Candidate]
    /// What the move is, in a word or two: "Single", "Pair", or its technique.
    public var title: String
    /// The technique behind it, for its lesson and to count it. Nil for a pair or a fix.
    public var technique: Technique?
    /// It puts right something the player did: a wrong digit, a clash, a note they need.
    public var isFix = false
    /// A hint's first two levels: that there's something to do, then what kind of move it is (nil skips that level).
    public var nudge: String
    public var about: String?
    /// Why: the reasoning, for the player to read.
    public var text: String
    /// A hint's whole answer, when it isn't just what to do and then why.
    public var answer: String?
    /// Where to look and what to ask there, for a move found by scanning. A hint gives it in place of `houses`.
    public var scan: String?
    /// Where to look.
    public var houses: [Int] = []
    /// What the reasoning uses, to draw: cells and notes, a chain's links, the reasons spots are
    /// ruled out, and a technique's shape (in place of the highlights).
    public var highlights: [Highlight] = []
    public var links: [ChainLink] = []
    public var rays: [GuideRay] = []
    public var shape: GuideShape?
    /// Some of it is done: `items` are the rest.
    public var isPartDone = false

    init(_ kind: Kind, _ items: [Candidate], title: String, technique: Technique? = nil, nudge: String, about: String? = nil, text: String) {
        let digits = items.map(\.digit).reduce(into: [Int]()) { if !$0.contains($1) { $0.append($1) } }
        self.kind = kind; self.items = digits.flatMap { d in items.filter { $0.digit == d } }; self.title = title; self.technique = technique
        self.nudge = nudge; self.about = about; self.text = text
    }

    /// A technique's step to carry out, on a board that has every note it uses.
    public init(_ s: Step, values: [UInt8], notes: [DigitMask]) {
        let places = !s.placements.isEmpty, t = s.technique
        self.init(places ? .place : .removeNotes, places ? s.placements : s.eliminations, title: t.name, technique: t,
                  nudge: Self.nudge(places: places, s.difficulty), about: Self.about(t), text: s.explanation)
        answer = s.explanation
        houses = s.houses
        highlights = s.highlights
        links = s.links
        guard let drawing = GuideDrawing(s, values: values, notes: notes) else { return }
        // Drawn as its reasons or its shape, in place of the notes those already show.
        rays = drawing.rays
        shape = drawing.shape
        if places { highlights.removeAll { h in !s.placements.contains { $0.cell == h.cell } } }
        if shape != nil {
            highlights.removeAll { $0.role != .ghost }
            links = []
            // A wing's text walks through its shape.
            if let walk = GuideShape.text(s, digit: digit, notes: notes) { text = walk; answer = nil }
        }
    }

    static func nudge(places: Bool, _ difficulty: Difficulty) -> String {
        "You can \(places ? "place a digit" : "remove a note"). Look for \(difficulty.article) move."
    }
    static func about(_ t: Technique) -> String { "Try \(t.name). \(t.summary)" }

    /// The digit to enter now, and the cells still to change with it.
    public var digit: Int { items[0].digit }
    public var cells: [Int] { items.filter { $0.digit == digit }.map(\.cell) }
    /// Whether the move writes notes (a drag), rather than a digit.
    public var isNotes: Bool { kind == .addNotes || kind == .removeNotes }

    /// What's left once the player has started it. Nil when it's done, not started, or overtaken: a
    /// cell to note has been filled, can't hold the note any more, or had it crossed out.
    func rest(_ j: Journal) -> GuideMove? {
        let values = j.values, notes = j.notes, ruledOut = j.ruledOut
        var m = self
        m.items = items.filter { x in
            switch kind {
            case .place: values[x.cell] == 0
            case .addNotes: notes[x.cell] & Mask.bit(x.digit) == 0
            case .removeNotes: notes[x.cell] & Mask.bit(x.digit) != 0
            case .clear: Int(values[x.cell]) == x.digit
            }
        }
        m.isPartDone = isPartDone || m.items.count < items.count
        let overtaken = kind == .addNotes && items.contains {
            values[$0.cell] != 0 || BoardRules.candidates(at: $0.cell, values) & ~(ruledOut[$0.cell] & ~notes[$0.cell]) & Mask.bit($0.digit) == 0
        }
        return m.items.isEmpty || !m.isPartDone || overtaken ? nil : m
    }

    /// Whether this is `old` still being made: the same move, with some of it done.
    public func continues(_ old: GuideMove) -> Bool {
        kind == old.kind && title == old.title && text == old.text && Set(items).isSubset(of: old.items)
    }

    // MARK: Words

    /// Text for a hint level.
    public func hintText(_ level: HintLevel) -> String {
        if isPartDone { return "You've started this one. " + (level == .answer ? instruction + " " + text : words(level)) }
        return words(level)
    }

    /// The cells a hint points at: the pattern's, or when it isn't drawn, the ones to change.
    public var lookAt: [Int] {
        let pattern = highlights.map(\.cell) + (shape.map { $0.core + $0.ends } ?? [])
        return Set(pattern.isEmpty ? items.map(\.cell) : pattern).sorted()
    }

    private func words(_ level: HintLevel) -> String {
        switch level {
        case .nudge: return nudge
        case .technique: return about ?? nudge
        case .region:
            if let scan { return scan }
            var look = Set(houses.isEmpty ? Geometry.sharedHouses(lookAt) : houses)
            if look.isEmpty { look = Set(lookAt.map { 18 + Geometry.boxOf[$0] }) }
            return "Look at \(UnfinishedNotes.list(look.sorted().map(Geometry.houseName)))." + Highlight.ghostNote(highlights)
        case .pattern:
            return "Look at \(UnfinishedNotes.list(lookAt.map(Geometry.cellName)))." + Highlight.ghostNote(highlights)
        case .answer:
            return answer ?? (instruction + " " + text)
        }
    }

    /// What to do: "Note 4 and 5 in r9c4 and r9c7."
    var instruction: String {
        if isNotes && items.count > 8 { return kind == .addNotes ? "Add the green notes." : "Take out the red notes." }
        // Cells taking the same digits go together.
        var groups: [(digits: DigitMask, cells: [Int])] = []
        for (c, xs) in Dictionary(grouping: items, by: \.cell).sorted(by: { $0.key < $1.key }) {
            let ds = Mask.from(xs.map(\.digit))
            if let i = groups.firstIndex(where: { $0.digits == ds }) { groups[i].cells.append(c) } else { groups.append((ds, [c])) }
        }
        return groups.map { g in
            let ds = UnfinishedNotes.list(Mask.digits(g.digits).map(String.init)), cs = UnfinishedNotes.list(g.cells.map(Geometry.cellName))
            switch kind {
            case .place: return "\(cs) is \(ds)."
            case .addNotes: return "Note \(ds) in \(cs)."
            case .removeNotes, .clear: return "Take \(ds) out of \(cs)."
            }
        }.joined(separator: " ")
    }
}

extension BoardEdit {
    /// Does all of `m`. `style`: how a cell's first note is drawn.
    public mutating func apply(_ m: GuideMove, style: NoteKind) {
        for x in m.items {
            switch m.kind {
            case .place: place(x.digit, at: x.cell)
            case .clear: setValue(0, at: x.cell)
            case .addNotes: addNote(x.digit, at: x.cell, style: cell(x.cell).notes == 0 ? style : cell(x.cell).style)
            case .removeNotes: removeNote(x.digit, at: x.cell)
            }
        }
    }
}
