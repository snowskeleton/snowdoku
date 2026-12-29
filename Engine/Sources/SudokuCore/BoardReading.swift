/// What a board's empty cells can still hold, and for every digit they can't, why: the one answer to
/// "what can go here?" behind hints, the guide and their drawings.
///
/// A digit is out because a placed copy sees the cell, because the player crossed it out, or because
/// of a pattern in the player's notes: pointing, claiming, or a hidden or naked pair, triple or quad.
/// **A pattern counts only if the board agrees with it:** every spot the digit has left in the house
/// is noted (for a naked subset, the cells' notes hold everything the cells still can). So notes the
/// player hasn't got to yet, or only half wrote, prove nothing. The solution is never consulted.
///
/// Reading stops at the first pattern that rules out a note still on the board (`stale`). Everything
/// read before it is there for the player to see, so any reason given is one they can check.
public struct BoardReading: Sendable {
    /// Why a digit can't go in a cell.
    public enum Reason: Hashable, Sendable {
        /// `cell` holds the digit, and shares `house` with this one.
        case placed(cell: Int, house: Int)
        /// The player crossed it out (or a placement did, since taken back).
        case crossedOut
        /// Pointing or claiming: `house`'s copy is in one of `cells`, which are all in `to` as well.
        case confined(house: Int, to: Int, cells: [Int])
        /// `cells` hold `digits` in `house`: nothing else goes there, and they go nowhere else in it.
        case subset(house: Int, cells: [Int], digits: DigitMask)

        /// The house to look at to see it.
        var houses: [Int] {
            switch self {
            case .placed(_, let h), .confined(let h, _, _), .subset(let h, _, _): [h]
            case .crossedOut: []
            }
        }
    }

    public let values: [UInt8]
    public let notes: [DigitMask]
    /// What each empty cell can hold (0 for a filled one).
    public private(set) var candidates: [DigitMask]
    /// The first notes a pattern rules out, to cross out before reading on. They all have one reason.
    public private(set) var stale: [Candidate] = []
    private var reasons = [Reason?](repeating: nil, count: 81 * 10)

    private let largest: Int

    /// - Parameters:
    ///   - ruledOut: the notes crossed out of each cell (`Journal.ruledOut`).
    ///   - largest: the most cells in a pattern the player knows to look for (0: no patterns).
    public init(values: [UInt8], notes: [DigitMask], ruledOut: [DigitMask], largest: Int = 4) {
        self.values = values; self.notes = notes; self.largest = largest
        candidates = values.map { $0 == 0 ? Mask.all : 0 }
        for c in 0..<81 where values[c] == 0 {
            for h in Geometry.housesOfCell[c] {
                for p in Geometry.houses[h] where values[p] != 0 { cross(Int(values[p]), c, .placed(cell: p, house: h)) }
            }
            for d in Mask.digits(ruledOut[c]) { cross(d, c, .crossedOut) }
        }
        var news = largest > 0
        while news {
            news = confine()
            if !news { news = subsets() }
        }
    }

    // MARK: Asking

    public func noted(_ d: Int, _ c: Int) -> Bool { notes[c] & Mask.bit(d) != 0 }
    public func isPlaced(_ d: Int, in h: Int) -> Bool { Geometry.houses[h].contains { values[$0] == UInt8(d) } }
    /// Where `d` can still go in house `h`.
    public func spots(_ d: Int, in h: Int) -> [Int] { Geometry.houses[h].filter { candidates[$0] & Mask.bit(d) != 0 } }
    /// A digit whose only two spots in `h`, both noted, are among `cells`.
    func pair(in h: Int, within cells: [Int]) -> (digit: Int, cells: [Int])? {
        for d in 1...9 { if let s = written(d, in: h), s.count == 2, s.allSatisfy(cells.contains) { return (d, s) } }
        return nil
    }
    public func reason(_ x: Candidate) -> Reason? { reasons[x.cell * 10 + x.digit] }

    // MARK: Reading

    @discardableResult private mutating func cross(_ d: Int, _ c: Int, _ why: Reason) -> Bool {
        guard candidates[c] & Mask.bit(d) != 0 else { return false }
        candidates[c] &= ~Mask.bit(d)
        reasons[c * 10 + d] = why
        return true
    }

    /// Rules `digits` out of `cells`. Returns whether that was news. Stops at notes (`stale`).
    private mutating func rule(_ digits: DigitMask, outOf cells: [Int], _ why: Reason) -> Bool {
        let out = cells.flatMap { c in Mask.digits(candidates[c] & digits).map { Candidate(c, $0) } }
        stale = out.filter { noted($0.digit, $0.cell) }
        if !stale.isEmpty {
            for x in stale { reasons[x.cell * 10 + x.digit] = why }
            return false
        }
        for x in out { cross(x.digit, x.cell, why) }
        return !out.isEmpty
    }

    /// `d`'s spots in `h`, when it has more than one and the player noted them all.
    private func written(_ d: Int, in h: Int) -> [Int]? {
        let s = spots(d, in: h)
        return s.count > 1 && s.allSatisfy { noted(d, $0) } ? s : nil
    }

    /// Pointing and claiming.
    private mutating func confine() -> Bool {
        var news = false
        for h in Array(18..<27) + Array(0..<18) {
            for d in 1...9 {
                guard let cells = written(d, in: h) else { continue }
                for to in Geometry.sharedHouses(cells) where to != h {
                    let rest = Geometry.houses[to].filter { !cells.contains($0) }
                    if rule(Mask.bit(d), outOf: rest, .confined(house: h, to: to, cells: cells)) { news = true }
                    if !stale.isEmpty { return false }
                }
            }
        }
        return news
    }

    /// Pairs everywhere, then triples, then quads: the next one that rules something out.
    private mutating func subsets() -> Bool {
        guard stale.isEmpty else { return false }
        for size in 2...largest {
            for h in Array(18..<27) + Array(0..<18) {
                let house = Geometry.houses[h]
                // Hidden: digits with only these cells left. Naked: cells with only these digits left.
                let digits = (1...9).compactMap { d in written(d, in: h).map { (digit: d, cells: Set($0)) } }.filter { $0.cells.count <= size }
                let cells = house.filter { (2...size).contains(candidates[$0].nonzeroBitCount) && candidates[$0] & ~notes[$0] == 0 }
                var news = false
                forEachCombination(digits.count, size) { pick in
                    let on = pick.reduce(Set<Int>()) { $0.union(digits[$1].cells) }.sorted(), ds = Mask.from(pick.map { digits[$0].digit })
                    if on.count == size { news = rule(~ds, outOf: on, .subset(house: h, cells: on, digits: ds)) }
                    return !news && stale.isEmpty
                }
                if news || !stale.isEmpty { return news }
                forEachCombination(cells.count, size) { pick in
                    let on = pick.map { cells[$0] }, ds = on.reduce(DigitMask(0)) { $0 | candidates[$1] }
                    if ds.nonzeroBitCount == size { news = rule(ds, outOf: house.filter { !on.contains($0) }, .subset(house: h, cells: on, digits: ds)) }
                    return !news && stale.isEmpty
                }
                if news || !stale.isEmpty { return news }
            }
        }
        return false
    }

    // MARK: Explaining

    /// The reasons behind `out`, each once, that the board doesn't show by itself, in words ("" for none).
    public func explanation(of out: [Candidate]) -> String {
        var told: [Reason] = []
        for x in out { if let r = reason(x), !told.contains(r) { told.append(r) } }
        return told.compactMap { r in
            switch r {
            case .placed, .crossedOut: nil
            case .confined(let h, let to, let cells):
                "\(Geometry.houseName(h).sentenceCase)'s \(digits(of: r, in: out)) in \(PairSingle.or(cells.map(Geometry.cellName))), \(cells.count == 2 ? "both" : "all") in \(Geometry.houseName(to))."
            case .subset(let h, let cells, let ds):
                "\(UnfinishedNotes.list(cells.map(Geometry.cellName))) hold \(Geometry.houseName(h))'s \(UnfinishedNotes.list(Mask.digits(ds).map(String.init)))."
            }
        }.joined(separator: " ")
    }

    /// The digits `r` rules out: "5 is", or "5 and 6 are".
    private func digits(of r: Reason, in out: [Candidate]) -> String {
        let ds = Set(out.filter { reason($0) == r }.map(\.digit)).sorted().map(String.init)
        return UnfinishedNotes.list(ds) + (ds.count == 1 ? " is" : " are")
    }

    /// Every digit `cells` can't hold.
    public func excluded(from cells: [Int]) -> [Candidate] {
        cells.flatMap { c in Mask.digits(Mask.all & ~candidates[c]).map { Candidate(c, $0) } }
    }

    /// Why `cells` can hold only what's left in them, in words: the other digits are placed around them,
    /// except those a pattern rules out or that were crossed out (which the board doesn't show).
    public func explanation(ofCells cells: [Int]) -> String {
        let out = excluded(from: cells), left = cells.reduce(DigitMask(0)) { $0 | candidates[$1] }
        let unplaced = out.filter { if case .placed? = reason($0) { false } else { true } }
        let except = Mask.digits(Mask.from(unplaced.map(\.digit)) & ~left).map(String.init)
        let houses = cells.count == 1 ? "Its row, column and box" : "Their rows, columns and boxes"
        var parts = ["\(houses) have every other digit\(except.isEmpty ? "" : " except \(UnfinishedNotes.list(except))").", explanation(of: out)]
        let crossed = unplaced.filter { reason($0) == .crossedOut }
        if !crossed.isEmpty {
            let each = cells.compactMap { c in
                let ds = crossed.filter { $0.cell == c }.map { String($0.digit) }
                return ds.isEmpty ? nil : "\(Geometry.cellName(c))'s \(UnfinishedNotes.list(ds))"
            }
            parts.append("\(UnfinishedNotes.list(each)) \(crossed.count == 1 ? "was" : "were") crossed out.")
        }
        return parts.filter { !$0.isEmpty }.joined(separator: " ")
    }

    /// The same reasons drawn: one ray for each, from every note that makes it, across the cells it rules out.
    public func rays(_ out: [Candidate]) -> [GuideRay] {
        var rays: [GuideRay] = [], drawn: [Reason] = []
        for x in out {
            guard let r = reason(x) else { continue }
            var ray: GuideRay
            switch r {
            case .placed(let p, let h): ray = GuideRay(from: [p], line: h < 18 ? h : nil)
            case .crossedOut: ray = GuideRay(from: [], line: nil)
            case .confined(_, let to, let cells): ray = GuideRay(from: cells, notes: cands(cells, x.digit), line: to < 18 ? to : nil)
            case .subset(let h, let cells, let ds):
                let held = cells.flatMap { c in Mask.digits(candidates[c] & ds).map { Candidate(c, $0) } }
                ray = GuideRay(from: cells, notes: held, line: h < 18 ? h : nil)
            }
            if let i = drawn.firstIndex(of: r) {
                // Another cell it rules out, or another digit the same cells hold.
                if !rays[i].crossed.contains(x.cell) { rays[i].crossed.append(x.cell) }
                rays[i].notes += ray.notes.filter { !rays[i].notes.contains($0) }
            } else {
                ray.crossed = [x.cell]
                rays.append(ray); drawn.append(r)
            }
        }
        return rays
    }
}
