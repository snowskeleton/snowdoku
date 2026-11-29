/// An Almost Locked Set: N cells in one house holding exactly N+1 candidates.
struct ALSet {
    let cells: CellSet
    let list: [Int]
    let digits: DigitMask
    let byDigit: [CellSet]   // index 1...9
    /// Per digit, the cells outside the set holding it that see all of the set's instances.
    let seen: [CellSet]
    let house: Int

    var name: String { "\(Geometry.cellsName(list)) {\(Mask.digits(digits).map(String.init).joined())}" }
}

/// ALS Chain's limits: at most this many sets (as in HoDoKu), and this many search nodes for
/// turning one removal into a chain of distinct sets.
public let alsChainMaxLength = 7
public let alsChainPathBudget = 20_000

/// Every ALS on the board. With no size limit (an empty house of n cells can hold ALSs of up to
/// n - 1 cells): the big ones are what HoDoKu finds and we used to miss, and they cost little.
func findALS(_ b: Board, maxSize: Int = 8) -> [ALSet] {
    var seen = Set<CellSet>()
    var result: [ALSet] = []
    for h in 0..<27 {
        let empty = Geometry.houses[h].filter { b.isEmpty($0) }
        for k in 1...max(1, min(maxSize, empty.count)) where k <= empty.count {
            forEachCombination(empty.count, k) { idx in
                let cells = idx.map { empty[$0] }
                let u = b.union(cells)
                guard u.nonzeroBitCount == k + 1 else { return true }
                let set = CellSet(cells)
                guard seen.insert(set).inserted else { return true }
                var by = Array(repeating: CellSet(), count: 10)
                var seen = by
                for d in Mask.digits(u) {
                    by[d] = CellSet(cells.filter { b.has($0, d) })
                    seen[d] = b.filter(Geometry.commonPeers(by[d]), d) - set
                }
                result.append(ALSet(cells: set, list: cells, digits: u, byDigit: by, seen: seen, house: h))
                return true
            }
        }
    }
    return result
}

/// Digits that are restricted common candidates of two non-overlapping ALSs:
/// every instance in A sees every instance in B.
func restrictedCommons(_ a: ALSet, _ b: ALSet) -> DigitMask {
    guard a.cells.isDisjoint(with: b.cells) else { return 0 }
    var r: DigitMask = 0
    var m = a.digits & b.digits
    while m != 0 {
        let d = m.trailingZeroBitCount + 1
        m &= m &- 1
        // b's instances hold d and lie outside a, so seeing all of a's means being in a.seen[d].
        if b.byDigit[d].isSubset(of: a.seen[d]) { r |= Mask.bit(d) }
    }
    return r
}

func alsHighlights(_ sets: [ALSet], _ b: Board) -> [Highlight] {
    let roles: [Highlight.Role] = [.colorA, .colorB, .colorC, .colorD]
    var hl: [Highlight] = []
    for (i, s) in sets.enumerated() {
        for c in s.list { for d in Mask.digits(b.candidates[c]) { hl.append(Highlight(c, d, roles[i % 4])) } }
    }
    return hl
}

struct ALSXZ: Strategy {
    let technique = Technique.alsXZ
    func find(_ b: Board, _ out: inout StepCollector) {
        let sets = findALS(b)
        for i in 0..<sets.count {
            for j in (i + 1)..<max(i + 1, sets.count) {
                let A = sets[i], B = sets[j]
                let rcc = restrictedCommons(A, B)
                guard rcc != 0 else { continue }
                if rcc.nonzeroBitCount >= 2 {
                    doublyLinked(A, B, rcc, b, &out)
                    if out.done { return }
                    continue
                }
                for x in Mask.digits(rcc) {
                    var elims: [Candidate] = []
                    for z in Mask.digits(A.digits & B.digits & ~Mask.bit(x)) {
                        let zc = A.byDigit[z] | B.byDigit[z]
                        elims += b.filter(Geometry.commonPeers(zc) - A.cells - B.cells, z).map { Candidate($0, z) }
                    }
                    guard !elims.isEmpty else { continue }
                    out.add(Step(technique, eliminations: elims, houses: [A.house, B.house], highlights: alsHighlights([A, B], b),
                                 explanation: "ALS-XZ: \(A.name) and \(B.name) are almost locked sets sharing the restricted common \(x) (it can be in only one of them). So one of them becomes locked, and any common digit must appear in the cells it touches: \(describeEliminations(elims))."))
                    if out.done { return }
                }
            }
        }
    }
}

extension ALSXZ {
    /// Two restricted commons: neither ALS can give up both (it would have too few digits for its
    /// cells), and each common can sit in only one of them, so each ALS keeps exactly one common and
    /// all its other digits. Both ALSs are then locked sets.
    func doublyLinked(_ A: ALSet, _ B: ALSet, _ rcc: DigitMask, _ b: Board, _ out: inout StepCollector) {
        var elims = Set<Candidate>()
        let both = A.cells | B.cells
        for x in Mask.digits(rcc) {
            for c in b.filter(Geometry.commonPeers(A.byDigit[x] | B.byDigit[x]) - both, x) { elims.insert(Candidate(c, x)) }
        }
        for s in [A, B] {
            for d in Mask.digits(s.digits & ~rcc) {
                for c in b.filter(Geometry.commonPeers(s.byDigit[d]) - s.cells, d) { elims.insert(Candidate(c, d)) }
            }
        }
        guard !elims.isEmpty else { return }
        let list = elims.sorted { ($0.cell, $0.digit) < ($1.cell, $1.digit) }
        let xs = Mask.digits(rcc).map(String.init).joined(separator: " and ")
        out.add(Step(technique, eliminations: list, houses: [A.house, B.house], highlights: alsHighlights([A, B], b),
                     explanation: "Doubly linked ALS-XZ: \(A.name) and \(B.name) are almost locked sets sharing two restricted commons, \(xs) (each can be in only one of them). Neither set can lose both, or it would have too few digits for its cells, so each keeps one of them and every other digit it holds: both become locked sets. \(xs) must go in their cells, and each set's other digits stay inside it: \(describeEliminations(list))."))
    }
}

struct ALSXYWing: Strategy {
    let technique = Technique.alsXYWing
    func find(_ b: Board, _ out: inout StepCollector) {
        let sets = findALS(b)
        var nbrs: [[(Int, DigitMask)]] = Array(repeating: [], count: sets.count)
        for i in 0..<sets.count {
            for j in (i + 1)..<max(i + 1, sets.count) {
                let r = restrictedCommons(sets[i], sets[j])
                if r != 0 { nbrs[i].append((j, r)); nbrs[j].append((i, r)) }
            }
        }
        for c in 0..<sets.count {
            let list = nbrs[c]
            for p in 0..<list.count {
                for q in (p + 1)..<max(p + 1, list.count) {
                    let (ai, ar) = list[p], (bi, br) = list[q]
                    let A = sets[ai], B = sets[bi], C = sets[c]
                    guard A.cells.isDisjoint(with: B.cells) else { continue }
                    for x in Mask.digits(ar) {
                        for y in Mask.digits(br) where y != x {
                            var elims: [Candidate] = []
                            for z in Mask.digits(A.digits & B.digits & ~Mask.bit(x) & ~Mask.bit(y)) {
                                let zc = A.byDigit[z] | B.byDigit[z]
                                elims += b.filter(Geometry.commonPeers(zc) - A.cells - B.cells - C.cells, z).map { Candidate($0, z) }
                            }
                            guard !elims.isEmpty else { continue }
                            out.add(Step(technique, eliminations: elims, houses: [A.house, B.house, C.house], highlights: alsHighlights([C, A, B], b),
                                         explanation: "ALS-XY-Wing: pivot ALS \(C.name) links to \(A.name) via \(x) and to \(B.name) via \(y). Either way, one of the wings becomes locked: \(describeEliminations(elims))."))
                            if out.done { return }
                        }
                    }
                }
            }
        }
    }
}

struct DeathBlossom: Strategy {
    let technique = Technique.deathBlossom
    func find(_ b: Board, _ out: inout StepCollector) {
        let sets = findALS(b)
        for stem in 0..<81 where b.isEmpty(stem) && (2...3).contains(b.candidates[stem].nonzeroBitCount) {
            let sd = Mask.digits(b.candidates[stem])
            var petals: [[Int]] = []
            for d in sd {
                petals.append(sets.indices.filter { i in
                    let s = sets[i]
                    return !s.cells.contains(stem) && s.digits & Mask.bit(d) != 0 && s.byDigit[d].isSubset(of: Geometry.peerSets[stem])
                })
            }
            guard petals.allSatisfy({ !$0.isEmpty }) else { continue }
            var choice: [Int] = []
            func recurse(_ k: Int, _ used: CellSet, _ common: DigitMask) -> Bool {
                if k == sd.count {
                    let zs = common & ~b.candidates[stem]
                    for z in Mask.digits(zs) {
                        var zc = CellSet()
                        for i in choice { zc |= sets[i].byDigit[z] }
                        let elims = b.filter(Geometry.commonPeers(zc) - used - CellSet([stem]), z).map { Candidate($0, z) }
                        guard !elims.isEmpty else { continue }
                        let ps = choice.map { sets[$0] }
                        out.add(Step(technique, eliminations: elims, highlights: [Highlight(stem, 0, .pattern)] + alsHighlights(ps, b),
                                     explanation: "Death Blossom: stem \(Geometry.cellName(stem)) has candidates \(sd.map(String.init).joined(separator: "/")). Each choice locks one petal (\(ps.map(\.name).joined(separator: "; "))), and every petal then holds \(z): \(describeEliminations(elims))."))
                        if out.done { return false }
                    }
                    return true
                }
                for i in petals[k] where sets[i].cells.isDisjoint(with: used) {
                    let nc = common & sets[i].digits
                    if nc & ~b.candidates[stem] == 0 { continue }
                    choice.append(i)
                    let cont = recurse(k + 1, used | sets[i].cells, nc)
                    choice.removeLast()
                    if !cont { return false }
                }
                return true
            }
            if !recurse(0, CellSet(), Mask.all) { return }
        }
    }
}

/// Chains of 4 to 7 ALSs linked by restricted common candidates (shorter ones are ALS-XZ /
/// ALS-XY-Wing; HoDoKu also stops at 7). Neighbors in the chain must not overlap, but other sets
/// may: if a target cell held z, the first set would lose z and so hold the first link's digit,
/// which pushes each set in turn onto its next link's digit, until the last set loses both its
/// link digit and z.
///
/// A position can hold tens of thousands of such chains, so instead of walking them one by one
/// the search works per start set A, in layers: after k links, which (set, link digit it was
/// entered by) states can be reached, and with which first-link digits (a digit mask per state;
/// the first link's digit matters because it can't be the removed digit). That costs a few
/// passes over the links per start, whatever the number of chains, and finds every removal a
/// chain of up to 7 sets makes. For each removal a guided search through the layers then finds
/// an actual chain with no set used twice. Shorter chains come first, and the solver's step is
/// the shortest chain on the board.
struct ALSChain: Strategy {
    let technique = Technique.alsChain
    var maxLength = alsChainMaxLength
    /// Search nodes allowed for turning one reachable removal into a chain of distinct sets.
    var pathBudget = alsChainPathBudget

    func find(_ b: Board, _ out: inout StepCollector) { _ = search(b, &out) }

    /// The search itself; returns the link steps it took and how many removals it found reachable
    /// but couldn't turn into a chain of distinct sets.
    func search(_ b: Board, _ out: inout StepCollector) -> (work: Int, failed: Int) {
        let sets = findALS(b)
        let count = sets.count
        guard count >= 4 else { return (0, 0) }
        var nbrs: [[(Int, DigitMask)]] = Array(repeating: [], count: count)
        for i in 0..<count {
            for j in (i + 1)..<count {
                let r = restrictedCommons(sets[i], sets[j])
                if r != 0 { nbrs[i].append((j, r)); nbrs[j].append((i, r)) }
            }
        }
        // Digits each set could remove something with (its instances see some cell outside it).
        let removable: [DigitMask] = sets.map { s in
            Mask.digits(s.digits).reduce(0) { s.seen[$1].isEmpty ? $0 : $0 | Mask.bit($1) }
        }

        /// Digits z (other than the excluded ones) whose instances in sets a and z both see a cell.
        func targets(_ a: Int, _ z: Int, _ excluded: DigitMask) -> DigitMask {
            var r: DigitMask = 0
            var m = removable[a] & removable[z] & ~excluded
            while m != 0 {
                let d = m.trailingZeroBitCount + 1
                m &= m &- 1
                if !(sets[a].seen[d] & sets[z].seen[d] - sets[a].cells - sets[z].cells).isEmpty { r |= Mask.bit(d) }
            }
            return r
        }

        // Find-all mode reports a chain only when it removes something no earlier one did:
        // every removal once, instead of thousands of chains that repeat the first ones.
        var covered = [CellSet](repeating: CellSet(), count: 10)
        func removesNew(_ a: Int, _ z: Int, _ digits: DigitMask) -> Bool {
            var m = digits
            while m != 0 {
                let d = m.trailingZeroBitCount + 1
                m &= m &- 1
                if !(sets[a].seen[d] & sets[z].seen[d] - sets[a].cells - sets[z].cells - covered[d]).isEmpty { return true }
            }
            return false
        }

        // Ends for each start: later sets that remove something with it (each chain is found from
        // its lower-numbered end only).
        var ends: [[Int]] = Array(repeating: [], count: count)
        for s in 0..<count where removable[s] != 0 {
            for z in (s + 1)..<count where removable[s] & removable[z] != 0 && targets(s, z, 0) != 0 { ends[s].append(z) }
        }

        // reach[(k * count + n) * 9 + y - 1]: the first-link digits of walks of k links from the
        // start that enter set n by digit y. Walks may repeat sets; the path search below doesn't.
        let maxLinks = max(3, maxLength - 1)
        var reach = [DigitMask](repeating: 0, count: (maxLinks + 1) * count * 9)
        var isActive = [Bool](repeating: false, count: (maxLinks + 1) * count)
        var active: [[Int]] = Array(repeating: [], count: maxLinks + 1)
        var others = [DigitMask](repeating: 0, count: 9)
        var onPath = [Bool](repeating: false, count: count)
        var work = 0, failed = 0
        var best: (links: Int, step: Step)?

        func mark(_ k: Int, _ m: Int, _ y: Int, _ mask: DigitMask) {
            reach[(k * count + m) * 9 + y - 1] |= mask
            if !isActive[k * count + m] { isActive[k * count + m] = true; active[k].append(m) }
        }

        /// A chain from start s to end z of `links` links, the first by x1 and the last by y, with
        /// no set twice: (sets, link digits), or nil if none turns up within the path budget.
        func chain(_ s: Int, _ z: Int, _ y: Int, _ x1: Int, _ links: Int) -> ([Int], [Int])? {
            var path = [z], digits = [y]
            var nodes = 0
            onPath[s] = true; onPath[z] = true
            defer { for n in path { onPath[n] = false }; onPath[s] = false }
            /// Extends backward from set m, entered by y after k links.
            func back(_ m: Int, _ y: Int, _ k: Int) -> Bool {
                if k == 1 { return true }   // m is linked to s by x1 (the layer said so)
                for (n, r) in nbrs[m] where r & Mask.bit(y) != 0 && !onPath[n] {
                    let base = ((k - 1) * count + n) * 9
                    var xs = Mask.all & ~Mask.bit(y)
                    while xs != 0 {
                        let x = xs.trailingZeroBitCount + 1
                        xs &= xs &- 1
                        guard reach[base + x - 1] & Mask.bit(x1) != 0 else { continue }
                        nodes += 1
                        if nodes > pathBudget { return false }
                        onPath[n] = true; path.append(n); digits.append(x)
                        if back(n, x, k - 1) { return true }
                        onPath[n] = false; path.removeLast(); digits.removeLast()
                    }
                }
                return false
            }
            guard back(z, y, links) else { return nil }
            return ([s] + path.reversed(), digits.reversed())
        }

        func step(_ setIndices: [Int], _ links: [Int], _ zs: DigitMask) -> Step {
            let chain = setIndices.map { sets[$0] }
            let A = chain[0], Z = chain[chain.count - 1]
            var elims: [Candidate] = []
            for d in Mask.digits(zs) { elims += (A.seen[d] & Z.seen[d] - A.cells - Z.cells).map { Candidate($0, d) } }
            var text = A.name
            for (i, x) in links.enumerated() { text += " -\(x)- " + chain[i + 1].name }
            return Step(technique, eliminations: elims, highlights: alsHighlights(chain, b), complexity: chain.count,
                        explanation: "ALS Chain: \(text). If the first set doesn't hold the common digit, each set in turn becomes locked along the chain, so the last one does: \(describeEliminations(elims)).")
        }

        starts: for s in 0..<count where !ends[s].isEmpty {
            // First-step mode wants the shortest chain on the board: only shorter ones from here on.
            let limit = best.map { $0.links - 1 } ?? maxLinks
            guard limit >= 3 else { break }
            for k in 1...maxLinks {
                for n in active[k] {
                    isActive[k * count + n] = false
                    for y in 0..<9 { reach[(k * count + n) * 9 + y] = 0 }
                }
                active[k].removeAll(keepingCapacity: true)
            }
            for (m, r) in nbrs[s] {
                var ys = r
                while ys != 0 { let y = ys.trailingZeroBitCount + 1; ys &= ys &- 1; mark(1, m, y, Mask.bit(y)) }
            }
            for k in 1...limit {
                if k > 1 {
                    for n in active[k - 1] {
                        // For each digit y, the first-link digits of walks entering n by another digit
                        // (the next link must use a different digit from the one that came in).
                        let base = ((k - 1) * count + n) * 9
                        var below: DigitMask = 0
                        for y in 0..<9 { others[y] = below; below |= reach[base + y] }
                        var above: DigitMask = 0
                        for y in stride(from: 8, through: 0, by: -1) { others[y] |= above; above |= reach[base + y] }
                        for (m, r) in nbrs[n] {
                            var ys = r
                            while ys != 0 {
                                let y = ys.trailingZeroBitCount + 1
                                ys &= ys &- 1
                                work += 1
                                if others[y - 1] != 0 { mark(k, m, y, others[y - 1]) }
                            }
                        }
                    }
                }
                guard k >= 3 else { continue }
                for z in ends[s] where isActive[k * count + z] {
                    for y in 1...9 {
                        let x1s = reach[(k * count + z) * 9 + y - 1]
                        guard x1s != 0 else { continue }
                        let t = targets(s, z, Mask.bit(y))
                        var xs = x1s
                        while xs != 0 {
                            let x1 = xs.trailingZeroBitCount + 1
                            xs &= xs &- 1
                            let zs = t & ~Mask.bit(x1)
                            guard zs != 0, !out.findAll || removesNew(s, z, zs) else { continue }
                            guard let (path, links) = chain(s, z, y, x1, k) else { failed += 1; continue }
                            let found = step(path, links, zs)
                            if out.findAll {
                                for d in Mask.digits(zs) { covered[d] |= sets[s].seen[d] & sets[z].seen[d] - sets[s].cells - sets[z].cells }
                                out.add(found)
                            } else {
                                best = (k, found)
                                if k == 3 { break starts }
                                continue starts
                            }
                        }
                    }
                }
            }
        }
        if let best { out.add(best.step) }
        return (work, failed)
    }
}

/// ALS Chain search statistics for one position, for tuning (`sudokugen als-bench`).
public func alsChainSearch(_ b: Board, findAll: Bool, maxLength: Int = alsChainMaxLength, pathBudget: Int = alsChainPathBudget)
    -> (steps: [Step], work: Int, failed: Int) {
    var out = StepCollector(findAll: findAll)
    let r = ALSChain(maxLength: maxLength, pathBudget: pathBudget).search(b, &out)
    return (out.steps, r.work, r.failed)
}

/// Sue de Coq, in HoDoKu's extended form. C: two or more empty cells of a box/line intersection,
/// holding the digits V with |V| >= |C| + 2. CL: cells of the line outside C (with candidates VL),
/// CB: cells of the box outside C (VB), disjoint, at least one each; either part may use the
/// spare intersection cell. No digit of V may be in both VL and VB. Every digit of V then fits at
/// most once in the whole pattern (only in the box part, only in the line part, or only in C), and
/// a digit outside V at most once in CL and once in CB. When that maximum equals the number of
/// cells, every digit is used to the full: V's digits outside VL are locked into the box, VB's
/// into the box, and likewise for the line.
struct SueDeCoq: Strategy {
    let technique = Technique.sueDeCoq
    /// The most cells in the line part or the box part.
    static let maxPart = 4

    func find(_ b: Board, _ out: inout StepCollector) {
        for box in 0..<9 {
            for line in 0..<18 {
                let inter = Geometry.houseSets[18 + box] & Geometry.houseSets[line]
                guard inter.count == 3 else { continue }
                let ic = inter.filter { b.isEmpty($0) }
                guard ic.count >= 2 else { continue }
                let lineOutside = Geometry.houses[line].filter { b.isEmpty($0) && !inter.contains($0) }
                let boxOutside = Geometry.houses[18 + box].filter { b.isEmpty($0) && !inter.contains($0) }
                for k in 2...ic.count {
                    forEachCombination(ic.count, k) { cidx in
                        let C = cidx.map { ic[$0] }
                        let V = b.union(C)
                        guard V.nonzeroBitCount >= k + 2 else { return true }
                        // A spare intersection cell may join either part.
                        let spare = ic.filter { !C.contains($0) }
                        let lineRest = spare + lineOutside
                        for lk in 1...max(1, min(Self.maxPart, lineRest.count)) where lk <= lineRest.count {
                            forEachCombination(lineRest.count, lk) { lidx in
                                let L = lidx.map { lineRest[$0] }
                                let lm = b.union(L)
                                guard lm & V != 0 else { return true }
                                let boxRest = spare.filter { !L.contains($0) } + boxOutside
                                for bk in 1...max(1, min(Self.maxPart, boxRest.count)) where bk <= boxRest.count {
                                    forEachCombination(boxRest.count, bk) { bidx in
                                        let B = bidx.map { boxRest[$0] }
                                        let bm = b.union(B)
                                        guard bm & lm & V == 0, bm & V != 0 else { return true }
                                        let capacity = V.nonzeroBitCount + (lm & ~V).nonzeroBitCount + (bm & ~V).nonzeroBitCount
                                        guard capacity == k + lk + bk else { return true }
                                        let used = Set(C + L + B)
                                        let lineKill = lm | (V & ~bm)
                                        let boxKill = bm | (V & ~lm)
                                        var elims: [Candidate] = []
                                        for c in Geometry.houses[line] where b.isEmpty(c) && !used.contains(c) {
                                            for d in Mask.digits(b.candidates[c] & lineKill) { elims.append(Candidate(c, d)) }
                                        }
                                        for c in Geometry.houses[18 + box] where b.isEmpty(c) && !used.contains(c) {
                                            // A spare intersection cell is in both houses.
                                            let kill = inter.contains(c) ? boxKill & ~lineKill : boxKill
                                            for d in Mask.digits(b.candidates[c] & kill) { elims.append(Candidate(c, d)) }
                                        }
                                        guard !elims.isEmpty else { return true }
                                        let shared = bm & lm
                                        let extra = shared == 0 ? "" : " (\(Mask.digits(shared).map(String.init).joined(separator: ", ")) can be in both parts, once in each)"
                                        out.add(Step(technique, eliminations: elims, houses: [line, 18 + box],
                                                     highlights: C.map { Highlight($0, 0, .pattern) } + L.map { Highlight($0, 0, .colorA) } + B.map { Highlight($0, 0, .colorB) },
                                                     explanation: "Sue de Coq: the intersection cells \(Geometry.cellsName(C)) with \(Geometry.cellsName(L)) in \(Geometry.houseName(line)) and \(Geometry.cellsName(B)) in \(Geometry.houseName(18 + box)) have just enough digits to fill their cells\(extra), so each digit is locked into the line or the box: \(describeEliminations(elims))."))
                                        return !out.done
                                    }
                                    if out.done { return false }
                                }
                                return !out.done
                            }
                            if out.done { return false }
                        }
                        return !out.done
                    }
                    if out.done { return }
                }
            }
        }
    }
}
