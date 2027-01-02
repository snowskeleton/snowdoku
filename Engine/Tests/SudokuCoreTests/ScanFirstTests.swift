import Testing
@testable import SudokuCore

/// Once singles and pairs run out, the planner asks for the move a player with few notes would find:
/// where digits go before what cells hold, and only what leads to a digit.
@Suite struct ScanFirstTests {
    /// A Medium 3 (then Easy 3) a player got stuck on (Jan 1, 2027), with the digits and notes they had. Row 2's 1, 3
    /// and 5 fit in three cells, and only one of those notes is missing. Column 6 also has a naked
    /// triple, with a cell that has no notes at all, and it leads to no digit.
    static let values = Grid("51..4........2..4...36.7...9.1384..77...1.38.3.876.4........1..2.9.3.57413....86.")!
    static let notes = BoardReadingTests.notes([
        ("r1c3", [2]), ("r1c6", [3]), ("r1c7 r2c7", [7, 9]), ("r1c9", [8]), ("r2c2 r3c7", [9]), ("r2c4 r3c8", [1, 5]),
        ("r2c6", [1, 3, 5]), ("r2c9", [5, 8]), ("r3c1 r7c4 r9c4", [4]), ("r3c2", [2, 4, 9]), ("r3c5", [5]), ("r3c9", [1, 5, 8]),
        ("r4c2", [2, 5, 6]), ("r4c7", [2, 6]), ("r4c8 r6c2", [2, 5]), ("r5c2 r5c3", [2, 4, 5, 6]), ("r5c4 r5c6 r6c6", [2, 5, 9]),
        ("r5c9", [2, 5, 6, 9]), ("r6c8 r6c9", [1, 2, 5, 9]), ("r7c1", [4, 6, 8]), ("r7c2", [4, 5, 6, 7, 8]), ("r7c3", [4, 5, 6, 7]),
        ("r7c5 r9c5", [7]), ("r7c6", [6]), ("r7c8 r7c9", [2, 3, 9]), ("r8c2", [6, 8]), ("r8c4", [1]), ("r8c6", [1, 6]),
        ("r9c3", [4, 5, 7]), ("r9c9", [2, 9]),
    ])

    @Test func aHiddenTripleComesBeforeANakedOne() throws {
        let solution = try #require(BruteForce.solution(Self.values))
        var p = GuidedSolveTests.Player(Self.values, solution: solution)
        p.journal = Journal(values: Self.values.cells, notes: Self.notes)
        let next = p.next(level: .medium3), m = try #require(next)
        #expect(m.kind == .addNotes && m.technique == .hiddenTriple)
        #expect(m.items == [Candidate(Geometry.cell(1, 8), 3)])
        #expect(m.hintText(.region) == "Box 1 and column 7 both have 1, 3, and 5. Where can they go in row 2?")
        // Nothing but what gets to the digit.
        var titles = [m.title]
        p.follow(m, m.items)
        while let m = p.next(level: .medium3), titles.count < 20 {
            titles.append(m.title)
            p.follow(m, m.items)
            if m.kind == .place { #expect(m.items == [Candidate(Geometry.cell(2, 8), 8)]); break }
        }
        #expect(titles == ["Hidden Triple", "Hidden Triple", "Pair", "Pointing", "Single"])
    }

    /// The naked triple is on the way in the full-notes order, and the digit doesn't need it.
    @Test func stepsTheDigitDoesNotNeedAreSkipped() throws {
        let board = Board(Self.values), solver = HumanSolver(method: .fullNotes)
        let first = try #require(solver.nextStep(board, level: .medium3)), needed = try #require(solver.nextNeededStep(board, level: .medium3))
        #expect(first.technique != .hiddenTriple)
        #expect(needed.technique == .hiddenTriple && needed.houses == [1])
    }

    /// The needed step is one that's there to make now, and right.
    @Test func neededStepsAreSound() throws {
        for b in try GuidedSolveTests.sample(upTo: .master3) {
            let solution = BruteForce.solution(b.puzzle)!, solver = HumanSolver.guide(), level = b.rating.techniqueLevel
            var board = Board(b.puzzle), n = 0
            while !board.isSolved, n < 500, let s = solver.nextNeededStep(board, level: level) {
                n += 1
                #expect(s.placements.allSatisfy { solution[$0.cell] == $0.digit } && s.eliminations.allSatisfy { solution[$0.cell] != $0.digit })
                let before = board
                board.apply(s)
                if board == before { Issue.record("\(s.technique) changes nothing"); break }
            }
            #expect(board.isSolved, "\(b.puzzle.string)")
        }
    }

    /// A scan names only houses that do have every digit, and never the cells to find.
    @Test func scansSayWhatTheBoardShows() {
        let read = BoardReading(values: Self.values.cells, notes: Self.notes, ruledOut: BoardReadingTests.none)
        let at = BoardReadingTests.at
        #expect(GuidedSolve.scan(for: [1, 3], in: 1, others: at("r2c7"), read) == "Column 7 has 1 and 3. Where can they go in row 2?")
        #expect(GuidedSolve.scan(for: [6, 7], in: 1, others: at("r2c1"), read) == "Where can 6 and 7 go in row 2?")
    }
}
