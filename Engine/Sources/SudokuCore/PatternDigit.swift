extension Step {
    /// The digit a step's pattern is easiest to spot on, for a tutorial to pick out on the board.
    ///
    /// A one-digit pattern (fish, kites, coloring) is about its digit. Otherwise the digit with the
    /// fewest spots in the pattern's houses stands out: a Unique Rectangle Type 4 is seen by the
    /// digit locked into the two roof cells, even though the other digit is the one removed, and a
    /// hidden pair by the two digits with two spots each. Ties go to the digit the step removes or
    /// places most, then to the one the pattern shows most.
    public func patternDigit(in board: Board) -> Int? {
        let shown = highlights.filter { $0.digit != 0 && $0.role != .ghost }
        var digits = Set(shown.map(\.digit))
        if digits.isEmpty { digits = Set(placements.map(\.digit) + eliminations.map(\.digit)) }
        guard digits.count > 1 else { return digits.first }
        var houses = self.houses.isEmpty ? Geometry.sharedHouses(patternCells.array) : self.houses
        if houses.isEmpty {
            // No house holds the whole pattern: any house holding two of its cells.
            let cells = patternCells
            houses = (0..<27).filter { (Geometry.houseSets[$0] & cells).count >= 2 }
        }
        func spots(_ d: Int) -> Int {
            houses.map { h in Geometry.houses[h].filter { board.isEmpty($0) && board.has($0, d) }.count }
                .filter { $0 > 0 }.min() ?? 9
        }
        func uses(_ d: Int) -> Int { (placements + eliminations).filter { $0.digit == d }.count }
        func shownCount(_ d: Int) -> Int { shown.filter { $0.digit == d }.count }
        return digits.min { a, b in
            (spots(a), -uses(a), -shownCount(a), a) < (spots(b), -uses(b), -shownCount(b), b)
        }
    }
}
