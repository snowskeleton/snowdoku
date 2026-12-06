import Foundation
import Testing
import SudokuCore
@testable import Snowdoku

/// "Show mistakes one move later" holds a wrong digit that breaks no rule until the next move,
/// which it stops. Only Check against solution ever tells the player about such a digit, so the
/// delay applies there alone; with Rule conflicts it must never stop a move or mark the digit.
@MainActor @Suite(.serialized) struct DelayedMistakesGameTests {
    static let puzzle = SmartEntryGameTests.puzzle
    static func cell(_ r: Int, _ c: Int) -> Int { (r - 1) * 9 + c - 1 }

    func makeGame(mode: MistakeMode, delay: Bool = true) -> Game {
        UserDefaults.standard.setVolatileDomain(["smartEntry": false, "smartEntrySkipsClashes": false, "autoRemoveNotes": true,
                                                 "delayMistakes": delay, "mistakeMode": mode.rawValue, "noteNotation": "auto"],
                                                forName: UserDefaults.argumentDomain)
        let grid = Grid(Self.puzzle)!
        guard case .unique(let solution) = BruteForce.analyze(grid) else { fatalError("not unique") }
        return Game(GeneratedPuzzle(puzzle: grid, solution: solution, rating: Rater.rate(grid, solution: solution)))
    }

    /// A digit that's wrong in `c` but breaks no rule on the starting board.
    func wrongDigit(_ c: Int, in game: Game) -> Int {
        (1...9).first { d in d != game.solution[c] && !Geometry.peers[c].contains { game.values[$0] == UInt8(d) } }!
    }

    /// An empty cell away from `c`'s houses, for the next move.
    func elsewhere(_ c: Int, in game: Game) -> Int {
        (0..<81).first { $0 != c && game.values[$0] == 0 && !Geometry.peers[c].contains($0) }!
    }

    @Test func withSolutionTheNextMoveStopsForTheWrongDigit() {
        let game = makeGame(mode: .solution)
        let a = Self.cell(1, 3)
        game.place(wrongDigit(a, in: game), at: a)
        #expect(game.mistakes == 0 && game.isUnrevealed(a))
        let b = elsewhere(a, in: game)
        game.place(game.solution[b], at: b)
        #expect(game.values[b] == 0, "the move is stopped")
        #expect(game.mistakes == 1)
    }

    @Test func withRuleConflictsAWrongDigitIsNeverHeld() {
        let game = makeGame(mode: .conflicts)
        let a = Self.cell(1, 3)
        game.place(wrongDigit(a, in: game), at: a)
        #expect(!game.isUnrevealed(a))
        let b = elsewhere(a, in: game)
        game.place(game.solution[b], at: b)
        #expect(game.values[b] == UInt8(game.solution[b]), "the next move goes ahead")
        let ctx = BoardContext(game: game, mistakeMode: .conflicts, highlightSame: true, highlightPeers: true)
        #expect(!ctx.conflicts.contains(a), "nothing marks a wrong digit that breaks no rule")
    }

    /// A digit held under Check against solution, then the player switches to Rule conflicts:
    /// the next move still goes ahead.
    @Test func switchingToRuleConflictsLetsAHeldDigitGo() {
        let game = makeGame(mode: .solution)
        let a = Self.cell(1, 3)
        game.place(wrongDigit(a, in: game), at: a)
        #expect(game.isUnrevealed(a))
        UserDefaults.standard.setVolatileDomain(["smartEntry": false, "smartEntrySkipsClashes": false, "autoRemoveNotes": true,
                                                 "delayMistakes": true, "mistakeMode": "conflicts", "noteNotation": "auto"],
                                                forName: UserDefaults.argumentDomain)
        let b = elsewhere(a, in: game)
        game.place(game.solution[b], at: b)
        #expect(game.values[b] == UInt8(game.solution[b]))
        #expect(game.mistakes == 1, "counted as an undelayed slip would have been")
    }
}
