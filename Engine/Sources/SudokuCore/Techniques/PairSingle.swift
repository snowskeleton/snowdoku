/// Pair Single: a hidden single a Snyder player sees, once the box marks are counted. The Snyder
/// method notes a digit in a box only when it has two spots there (or three on one row or column):
///
/// - A **mark** is a digit's 2 or 3 spots in a box, all on one row or column. The digit must go on
///   that line inside the box, so the line's other cells, in other boxes, can't hold it.
/// - A **lock** is two digits whose only spots in a house are the same two cells: a box's two
///   digits marked on the same two cells, or a row's or column's hidden pair, often across two
///   boxes. Those cells hold those two digits, so no other digit can go there.
///
/// When marks and locks leave a digit one spot in a box (or a row or column), it goes there. This
/// is Pointing and a hidden single in one look, the way a player without full notes finds it. Marks
/// count one level deep: a mark that exists only because another mark blocked a spot isn't used.
struct PairSingle: Strategy {
    let inBox: Bool
    var technique: Technique { inBox ? .pairSingleBox : .pairSingleLine }

    /// What rules a spot out: a mark of the digit in another box, or a lock on the spot itself.
    enum Reason: Hashable {
        case mark(box: Int, line: Int, cells: [Int])
        case lock(house: Int, cells: [Int], digits: [Int])
    }

    func find(_ b: Board, _ out: inout StepCollector) {
        let locks = Self.locks(b)
        for d in 1...9 {
            let marks = Self.marks(b, d)
            guard !marks.isEmpty || !locks.isEmpty else { continue }
            for h in inBox ? 18..<27 : 0..<18 {
                guard !b.isPlaced(d, in: h) else { continue }
                let spots = b.positions(d, h)
                guard spots.count >= 2 else { continue }
                var reasons: [Reason] = []
                var left: [Int] = []
                for c in spots {
                    if let r = Self.reason(c, d, marks: marks, locks: locks, preferring: reasons) {
                        if !reasons.contains(r) { reasons.append(r) }
                    } else {
                        left.append(c)
                        if left.count > 1 { break }
                    }
                }
                guard left.count == 1 else { continue }
                out.add(step(target: left[0], d, house: h, reasons))
                if out.done { return }
            }
        }
    }

    /// A digit's marks: boxes where its 2 or 3 spots sit on one line.
    static func marks(_ b: Board, _ d: Int) -> [Reason] {
        var r: [Reason] = []
        for box in 0..<9 {
            let h = 18 + box
            let n = b.positionMask(d, h).nonzeroBitCount
            guard n == 2 || n == 3 else { continue }
            let cells = b.positions(d, h)
            for line in Geometry.sharedHouses(cells) where line < 18 {
                r.append(.mark(box: box, line: line, cells: cells))
            }
        }
        return r
    }

    /// Every house's locks: two digits whose only spots in the house are the same two cells. Boxes
    /// first, the way a Snyder player sees them.
    static func locks(_ b: Board) -> [Reason] {
        var r: [Reason] = []
        var seen = Set<[Int]>()
        for h in Array(18..<27) + Array(0..<18) {
            let masks = (1...9).map { b.isPlaced($0, in: h) ? 0 : b.positionMask($0, h) }
            for i in 0..<9 where masks[i].nonzeroBitCount == 2 {
                for j in (i + 1)..<9 where masks[j] == masks[i] {
                    let cells = Mask.indices(masks[i]).map { Geometry.houses[h][$0] }
                    guard seen.insert(cells + [i + 1, j + 1]).inserted else { continue }
                    r.append(.lock(house: h, cells: cells, digits: [i + 1, j + 1]))
                }
            }
        }
        return r
    }

    /// Why `d` can't go in `c`, if a mark or lock says so. Reasons already in use come first, so
    /// the explanation names as few as it can.
    static func reason(_ c: Int, _ d: Int, marks: [Reason], locks: [Reason], preferring used: [Reason]) -> Reason? {
        func rules(_ r: Reason) -> Bool {
            switch r {
            case .mark(let box, let line, _):
                return Geometry.boxOf[c] != box && Geometry.houseSets[line].contains(c)
            case .lock(_, let cells, let digits):
                return cells.contains(c) && !digits.contains(d)
            }
        }
        return used.first(where: rules) ?? marks.first(where: rules) ?? locks.first(where: rules)
    }

    func step(target c: Int, _ d: Int, house h: Int, _ reasons: [Reason]) -> Step {
        var highlights = [Highlight(c, d, .pattern)]
        var houses = [h]
        var why: [String] = []
        for r in reasons {
            switch r {
            case .mark(let box, let line, let cells):
                highlights += cells.map { Highlight($0, d, .secondary) }
                houses += [18 + box, line]
                why.append("Box \(box + 1)'s \(d) is in \(Geometry.houseName(line)), at \(Self.or(cells.map(Geometry.cellName))).")
            case .lock(let house, let cells, let digits):
                highlights += cells.flatMap { cell in digits.map { Highlight(cell, $0, .secondary) } }
                houses.append(house)
                why.append("\(Self.and(cells.map(Geometry.cellName))) hold \(Geometry.houseName(house))'s \(digits[0]) and \(digits[1]).")
            }
        }
        var seen = Set<Int>()
        houses = houses.filter { seen.insert($0).inserted }
        return Step(technique, placements: [Candidate(c, d)], houses: houses, highlights: highlights,
                    complexity: reasons.count,
                    explanation: why.joined(separator: " ") + " That leaves \(Geometry.cellName(c)) as the only place for \(d) in \(Geometry.houseName(h)).")
    }

    static func or(_ items: [String]) -> String {
        items.count < 3 ? items.joined(separator: " or ") : items.dropLast().joined(separator: ", ") + " or " + items.last!
    }
    static func and(_ items: [String]) -> String { items.joined(separator: " and ") }
}
