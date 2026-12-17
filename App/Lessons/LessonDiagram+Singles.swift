import SudokuCore

/// Pictures for the singles lessons. Each builder works out the crosses and arrows itself from
/// the solution grid, so a picture can't claim a deduction that isn't there.
extension LessonDiagram {
    /// A house with one empty cell, cropped to the house (a row or a box) or, for a column, which
    /// would be too thin on its own, the three columns of its stack.
    static func fullHouse(_ house: [Int], gap: Int) -> LessonDiagram {
        var d = LessonDiagram()
        let rs = house.map { $0 / 9 }, cs = house.map { $0 % 9 }
        if rs.min() == rs.max() || (rs.max()! - rs.min()! == 2 && cs.max()! - cs.min()! == 2) {
            d.rows = rs.min()!...rs.max()!
            d.cols = cs.min()!...cs.max()!
        } else {
            d.cols = cs[0] / 3 * 3...cs[0] / 3 * 3 + 2
        }
        d.show(house)
        d.tint(house, .house)
        d.ask(gap)
        return d
    }

    /// One digit and everything it rules out: its row, column, and box, with arrows to the edges.
    static func blocking(_ cell: Int) -> LessonDiagram {
        var d = LessonDiagram()
        let r = cell / 9, c = cell % 9
        d.tint(Self.peers(cell), .ruledOut)
        d.show([cell])
        d.rings = [cell]
        for end in [Self.cell(r, 0), Self.cell(r, 8), Self.cell(0, c), Self.cell(8, c)] where end != cell {
            d.arrows.append(Arrow(from: cell, to: end))
        }
        return d
    }

    /// A hidden single in a box: the box needs `digit`, the box's `filled` cells hold other
    /// digits, and copies of `digit` in the rows and columns through the box rule out the rest.
    /// Uses as few copies as it can.
    static func hiddenSingle(box b: Int, digit: Int, filled: [Int], arrows: Bool = true) -> LessonDiagram {
        var d = LessonDiagram()
        let cells = Self.box(b)
        let target = Self.find(digit, in: cells)
        d.tint(cells, .house)
        d.show(filled)
        let open = Set(cells).subtracting(filled).subtracting([target])
        // The box's rows and columns that don't go through the target, with the copy of the
        // digit each one has outside the box.
        let lines: [[Int]] = Set(cells.map { $0 / 9 }).subtracting([target / 9]).sorted().map(Self.row)
            + Set(cells.map { $0 % 9 }).subtracting([target % 9]).sorted().map(Self.col)
        let covering = Self.smallestCover(open, lines: lines)
        for line in covering {
            let source = Self.find(digit, in: line)
            let ruled = open.intersection(line)
            d.show([source])
            d.rings.insert(source)
            if arrows {
                d.crossed.formUnion(ruled)
                d.tint(ruled, .ruledOut)
                d.arrows.append(Arrow(from: source, to: Self.farthest(from: source, in: ruled)))
            }
        }
        d.ask(target)
        return d
    }

    /// A hidden single in a row or column: the line needs `digit`; each other empty cell sees a
    /// copy of it in its crossing line, or in its box when the box has the digit off this line.
    static func hiddenSingle(line: [Int], digit: Int, filled: [Int], arrows: Bool = true) -> LessonDiagram {
        var d = LessonDiagram()
        let isRow = line[0] / 9 == line[1] / 9
        let target = Self.find(digit, in: line)
        d.tint(line, .house)
        d.show(filled)
        let open = Set(line).subtracting(filled).subtracting([target])
        // Group the open cells by box: a box with the digit off this line rules out its whole
        // segment at once, worth it for two or more cells; otherwise each cell's crossing line.
        for b in Set(open.map(Self.boxOf)).sorted() {
            let segment = open.filter { Self.boxOf($0) == b }
            let boxSource = Self.find(digit, in: Self.box(b))
            let useBox = segment.count >= 2 && !line.contains(boxSource)
            for c in segment.sorted() {
                let source = useBox ? boxSource : Self.find(digit, in: isRow ? Self.col(c % 9) : Self.row(c / 9))
                d.show([source])
                d.rings.insert(source)
                if arrows {
                    d.crossed.insert(c)
                    d.tints[c] = .ruledOut
                    d.arrows.append(Arrow(from: source, to: c))
                }
            }
        }
        d.ask(target)
        return d
    }

    /// A naked single: the cell's row, column, and box show every digit but its own between them.
    /// The digits are spread over the three houses (`spread` picks which house each comes from).
    static func nakedSingle(_ cell: Int, arrows: Bool = true, spread: Int = 0) -> LessonDiagram {
        var d = LessonDiagram()
        let houses = [Self.row(cell / 9), Self.col(cell % 9), Self.box(Self.boxOf(cell))]
        d.tint(Set(houses.joined()), .house)
        for digit in 1...9 where digit != Self.solution[cell] {
            // Start at a house chosen by the digit, and move on if its copy is the cell itself.
            let order = (0..<3).map { houses[($0 + digit + spread) % 3] }
            let source = order.map { Self.find(digit, in: $0) }.first { $0 != cell }!
            d.show([source])
            if arrows { d.arrows.append(Arrow(from: source, to: cell)) }
        }
        d.ask(cell)
        return d
    }

    /// A Pair Single: `target` (a box or a line) needs `digit`, and its last open cells but one are
    /// ruled out by copies of the digit, by `filled` cells, and by a **pair**: the digit's two spots
    /// in another box (`pair`, noted), on one line that crosses the house. The box's copy is on that
    /// line, so the rest of the line can't have it. The builder works out which copies explain the
    /// pair box's other cells and the house's, using as few as it can, and checks that the pair
    /// really holds the box's copy.
    static func pairSingle(_ target: [Int], digit: Int, pair: [Int], filled: [Int], arrows: Bool = true) -> LessonDiagram {
        var d = LessonDiagram()
        let answer = Self.find(digit, in: target)
        let pairBox = Self.boxOf(pair[0])
        let pairCells = Self.box(pairBox)
        assert(pair.contains(Self.find(digit, in: pairCells)), "the pair must hold its box's copy")
        let line = pair[0] / 9 == pair[1] / 9 ? Self.row(pair[0] / 9) : Self.col(pair[0] % 9)
        let blocked = Set(target).intersection(line).subtracting(pairCells).subtracting(filled)
        assert(!blocked.isEmpty && !blocked.contains(answer), "the pair must block a cell of the house")
        // Rows, columns and boxes whose copy of the digit can be shown: none of them may pass
        // through the answer or the pair, which stay open.
        let keep = Set(pair + [answer])
        let houses = (0..<9).map(Self.row) + (0..<9).map(Self.col) + (0..<9).map(Self.box)
        let usable = houses.filter { keep.isDisjoint(with: $0) }
        let openTarget = Set(target).subtracting(filled).subtracting([answer]).subtracting(blocked)
        let openPair = Set(pairCells).subtracting(filled).subtracting(pair)
        let cover = Self.smallestCover(openTarget.union(openPair), lines: usable)

        // Every band the picture uses, at full width.
        let used = target + pairCells + cover.map { Self.find(digit, in: $0) }
        let rows = used.map { $0 / 9 }
        d.rows = rows.min()! / 3 * 3...rows.max()! / 3 * 3 + 2

        d.tint(target, .house)
        d.tint(pairCells, .house2)
        d.show(filled)
        for c in pair {
            d.notes[c] = [digit]
            d.marks[c] = [digit: .key]
        }
        for house in cover {
            let source = Self.find(digit, in: house)
            let ruled = openTarget.union(openPair).intersection(house)
            d.show([source])
            d.rings.insert(source)
            if arrows {
                d.crossed.formUnion(ruled)
                d.tint(ruled, .ruledOut)
                d.arrows.append(Arrow(from: source, to: Self.farthest(from: source, in: ruled)))
            }
        }
        if arrows {
            d.crossed.formUnion(blocked)
            d.tint(blocked, .ruledOut)
            let end = Self.farthest(from: pair[0], in: blocked)
            let start = pair.min { abs($0 / 9 - end / 9) + abs($0 % 9 - end % 9) < abs($1 / 9 - end / 9) + abs($1 % 9 - end % 9) }!
            d.arrows.append(Arrow(from: start, to: end))
        }
        d.ask(answer)
        return d
    }

    /// The fewest lines (tried smallest sets first) that together cover every cell.
    static func smallestCover(_ cells: Set<Int>, lines: [[Int]]) -> [[Int]] {
        let useful = lines.filter { !cells.isDisjoint(with: $0) }
        for size in 0...useful.count {
            for combo in combinations(useful.count, size) {
                let chosen = combo.map { useful[$0] }
                if cells.isSubset(of: Set(chosen.joined())) { return chosen }
            }
        }
        assertionFailure("no cover: the picture's filled cells leave a cell nothing rules out")
        return useful
    }

    static func combinations(_ n: Int, _ k: Int) -> [[Int]] {
        if k == 0 { return [[]] }
        if n < k { return [] }
        return combinations(n - 1, k - 1).map { $0 + [n - 1] } + combinations(n - 1, k)
    }

    static func farthest(from cell: Int, in cells: Set<Int>) -> Int {
        func dist(_ c: Int) -> Int { abs(c / 9 - cell / 9) + abs(c % 9 - cell % 9) }
        return cells.max { dist($0) < dist($1) }!
    }
}
