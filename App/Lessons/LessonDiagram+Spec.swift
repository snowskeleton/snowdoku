import SudokuCore

/// Building the schematic pictures of the notes-based lessons from short specs: cells are named
/// the way hints name them ("r2c5", 1-based), and a spec is a list like "r2c5=17 r3c1=4".
extension LessonDiagram {
    /// A picture of the whole board, or of the rows and columns given (1-based), with labels.
    static func board(rows: ClosedRange<Int> = 1...9, cols: ClosedRange<Int> = 1...9) -> LessonDiagram {
        var d = LessonDiagram()
        d.rows = rows.lowerBound - 1...rows.upperBound - 1
        d.cols = cols.lowerBound - 1...cols.upperBound - 1
        d.labels = true
        return d
    }

    /// "r2c5" → the cell's index.
    static func ref(_ s: Substring) -> Int {
        let parts = s.lowercased().dropFirst().split(separator: "c")
        return (Int(parts[0])! - 1) * 9 + Int(parts[1])! - 1
    }

    /// "r2c5=17 r3c1" → [(cell, digits)]; a cell without "=" has no digits.
    static func parse(_ spec: String) -> [(cell: Int, digits: [Int])] {
        spec.split(separator: " ").map { item in
            let halves = item.split(separator: "=")
            return (ref(halves[0]), halves.count > 1 ? halves[1].compactMap { Int(String($0)) } : [])
        }
    }

    static func cells(_ spec: String) -> [Int] { parse(spec).map(\.cell) }

    /// A house by name, 1-based: "r2", "c5" or "b9".
    static func house(_ name: String) -> [Int] {
        let n = Int(name.dropFirst())! - 1
        switch name.first {
        case "r": return row(n)
        case "c": return col(n)
        default: return box(n)
        }
    }

    /// Digits on the board: "r1c1=4 r5c5=9".
    mutating func given(_ spec: String) {
        for (c, ds) in Self.parse(spec) { digits[c] = ds.first }
    }

    /// Digits filled in while solving, not given (drawn green): "r1c1=4".
    mutating func solved(_ spec: String) {
        for (c, ds) in Self.parse(spec) { answers[c] = ds.first }
    }

    /// Notes: "r1c2=157". Adds to a cell's notes.
    mutating func note(_ spec: String) {
        for (c, ds) in Self.parse(spec) { notes[c] = Array(Set(notes[c] ?? []).union(ds)).sorted() }
    }

    /// The same note in several cells: `cands(5, "r1c2 r4c2")`.
    mutating func cands(_ digit: Int, _ cells: String) {
        for c in Self.cells(cells) { notes[c] = Array(Set(notes[c] ?? []).union([digit])).sorted() }
    }

    /// Picks out notes ("r1c2=5"), adding them if they aren't there yet.
    mutating func mark(_ spec: String, _ m: NoteMark) {
        note(spec)
        for (c, ds) in Self.parse(spec) { for d in ds { marks[c, default: [:]][d] = m } }
    }

    /// Notes the move removes, struck through in red.
    mutating func remove(_ spec: String) { mark(spec, .removed) }

    mutating func tint(_ cells: String, _ t: Tint) { tint(Self.cells(cells), t) }

    /// A link between two notes ("r1c2=5", "r1c8=5") or two cells ("r1c2").
    mutating func link(_ a: String, _ b: String, strong: Bool = true) {
        let x = Self.parse(a)[0], y = Self.parse(b)[0]
        links.append(Link(from: x.cell, fromDigit: x.digits.first, to: y.cell, toDigit: y.digits.first, strong: strong))
    }

    /// A chain of links, alternating strong and weak from the first: `chain("r1c2=5", "r1c8=5", "r4c8=5")`.
    mutating func chain(_ nodes: String..., firstStrong: Bool = true) {
        for i in nodes.indices.dropLast() {
            link(nodes[i], nodes[i + 1], strong: (i % 2 == 0) == firstStrong)
        }
    }

    /// An arrow from one cell to another.
    mutating func arrow(_ a: String, _ b: String, _ kind: Arrow.Kind = .rulesOut) {
        arrows.append(Arrow(from: Self.ref(Substring(a)), to: Self.ref(Substring(b)), kind: kind))
    }

    /// The move made: removed notes disappear, and placed digits go in.
    func applied(placing spec: String = "") -> LessonDiagram {
        var d = self
        for (c, ms) in marks {
            for (digit, m) in ms where m == .removed {
                d.notes[c]?.removeAll { $0 == digit }
                d.marks[c]?[digit] = nil
            }
        }
        for (c, ds) in Self.parse(spec) {
            d.answers[c] = ds.first
            d.notes[c] = nil
            d.marks[c] = nil
        }
        d.arrows = []
        return d
    }
}
