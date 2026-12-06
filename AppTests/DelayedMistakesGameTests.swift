import Foundation
import Testing
import SudokuCore
@testable import Snowdoku

/// "Show mistakes one move later" holds a digit the chosen mistake mode would mark until the
/// next move, which it stops: a wrong digit with Check against solution, one that repeats in a
/// row, column or box with Rule conflicts. Only Off turns it off.
@MainActor @Suite(.serialized) struct DelayedMistakesGameTests {
    static let puzzle = SmartEntryGameTests.puzzle
    static func cell(_ r: Int, _ c: Int) -> Int { (r - 1) * 9 + c - 1 }

    func set(mode: MistakeMode, delay: Bool = true) {
        UserDefaults.standard.setVolatileDomain(["smartEntry": false, "smartEntrySkipsClashes": false, "autoRemoveNotes": true,
                                                 "delayMistakes": delay, "mistakeMode": mode.rawValue, "noteNotation": "auto"],
                                                forName: UserDefaults.argumentDomain)
    }

    func makeGame(mode: MistakeMode, delay: Bool = true) -> Game {
        set(mode: mode, delay: delay)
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

    /// A digit already placed among `c`'s peers: wrong, and a rule conflict.
    func clashingDigit(_ c: Int, in game: Game) -> Int {
        Int(game.values[Geometry.peers[c].first { game.values[$0] != 0 }!])
    }

    @Test func withSolutionAClashingDigitIsHeldToo() {
        let game = makeGame(mode: .solution)
        let a = Self.cell(1, 3)
        game.place(clashingDigit(a, in: game), at: a)
        #expect(game.isUnrevealed(a) && game.mistakes == 0)
        #expect(game.shownConflicts.isEmpty, "neither it nor the digit it repeats is marked yet")
        let b = elsewhere(a, in: game)
        game.place(game.solution[b], at: b)
        #expect(game.values[b] == 0 && game.mistakes == 1)
        #expect(game.shownConflicts.contains(a))
    }

    @Test func withRuleConflictsAClashingDigitIsHeldUntilTheNextMove() {
        let game = makeGame(mode: .conflicts)
        let a = Self.cell(1, 3)
        game.place(clashingDigit(a, in: game), at: a)
        #expect(game.isUnrevealed(a) && game.mistakes == 0)
        #expect(game.shownConflicts.isEmpty)
        #expect(BoardContext(game: game, mistakeMode: .conflicts, highlightSame: true, highlightPeers: true).conflicts.isEmpty)
        let b = elsewhere(a, in: game)
        game.place(game.solution[b], at: b)
        #expect(game.values[b] == 0, "the move is stopped")
        #expect(game.mistakes == 1)
        #expect(BoardContext(game: game, mistakeMode: .conflicts, highlightSame: true, highlightPeers: true).conflicts.contains(a))
        game.place(game.solution[b], at: b)
        #expect(game.values[b] == UInt8(game.solution[b]), "the move after goes ahead")
    }

    @Test func fixingAHeldClashFirstNeverCountsIt() {
        let game = makeGame(mode: .conflicts)
        let a = Self.cell(1, 3)
        game.place(clashingDigit(a, in: game), at: a)
        game.selected = a
        game.erase()
        game.place(game.solution[a], at: a)
        #expect(game.values[a] == UInt8(game.solution[a]) && game.mistakes == 0)
    }

    /// With Rule conflicts a wrong digit that breaks no rule isn't marked, so nothing holds it.
    @Test func withRuleConflictsAWrongDigitThatBreaksNoRuleIsntHeld() {
        let game = makeGame(mode: .conflicts)
        let a = Self.cell(1, 3)
        game.place(wrongDigit(a, in: game), at: a)
        #expect(!game.isUnrevealed(a) && game.mistakes == 1)
        let b = elsewhere(a, in: game)
        game.place(game.solution[b], at: b)
        #expect(game.values[b] == UInt8(game.solution[b]), "the next move goes ahead")
    }

    @Test func withMistakesOffNothingIsHeld() {
        let game = makeGame(mode: .off)
        let a = Self.cell(1, 3)
        game.place(clashingDigit(a, in: game), at: a)
        #expect(!game.isUnrevealed(a) && game.mistakes == 1)
        let b = elsewhere(a, in: game)
        game.place(game.solution[b], at: b)
        #expect(game.values[b] == UInt8(game.solution[b]))
    }

    /// A digit held, then mistakes are turned off: the next move still goes ahead.
    @Test func turningMistakesOffLetsAHeldDigitGo() {
        let game = makeGame(mode: .conflicts)
        let a = Self.cell(1, 3)
        game.place(clashingDigit(a, in: game), at: a)
        #expect(game.isUnrevealed(a))
        set(mode: .off)
        let b = elsewhere(a, in: game)
        game.place(game.solution[b], at: b)
        #expect(game.values[b] == UInt8(game.solution[b]))
        #expect(game.mistakes == 1, "counted as an undelayed slip would have been")
    }
}
