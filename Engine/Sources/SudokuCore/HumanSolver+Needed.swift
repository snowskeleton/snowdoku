extension HumanSolver {
    /// The next step that leads to a digit: `nextStep`, unless the digit it's heading for can be placed
    /// without that step. Then it's the first step the digit does need. A player is asked to find, and
    /// to write notes for, only what gets them somewhere.
    ///
    /// It solves on to the next placement, then tries leaving out each step on the way, the last first.
    /// A step can go when every later one is still there to find without it.
    public func nextNeededStep(_ board: Board, level: Level = .beginner1) -> Step? {
        var path: [Step] = [], b = board
        // A digit further off than this isn't what the player is working toward.
        while path.count < 12, let s = nextStep(b, level: level) {
            path.append(s)
            if !s.placements.isEmpty { break }
            b.apply(s)
        }
        guard path.count > 1, path.last?.placements.isEmpty == false else { return path.first }
        for i in path.indices.dropLast().reversed() {
            let before = path[..<i].reduce(into: board) { $0.apply($1) }
            if canFollow(path[(i + 1)...], from: before) { path.remove(at: i) }
        }
        return path[0]
    }

    /// Whether `steps` can be made from `board`, each found again where it was.
    private func canFollow(_ steps: ArraySlice<Step>, from board: Board) -> Bool {
        var b = board
        for s in steps {
            guard allSteps(b, technique: s.technique).contains(where: { $0.isSameMove(as: s) }) else { return false }
            b.apply(s)
        }
        return true
    }
}

extension Step {
    /// The same pattern doing the same thing, though it may take out more or fewer notes.
    fileprivate func isSameMove(as s: Step) -> Bool {
        s.placements.isEmpty
            ? houses == s.houses && Set(highlights.map(\.cell)) == Set(s.highlights.map(\.cell)) && Set(eliminations).isSuperset(of: s.eliminations)
            : placements == s.placements
    }
}
