import Foundation
import Testing
import SudokuCore
@testable import Snowdoku

/// What a game's moves and its solve report count: a correct digit taken out and put back is one
/// move, cells Finish fills have none but the report says how many there were, and a guided game
/// says so.
@MainActor @Suite(.serialized) struct MoveTrackingTests {
    static let settings: [String: any Sendable] = ["reenterUndoes": false, "protectValues": true, "autoComplete": true,
                                                   "autoCompleteThreshold": 15]

    static func game() -> Game { GuidedGameTests.game(GuidedGameTests.easy, settings: settings) }

    static func takeOut(_ g: Game, _ c: Int) {
        g.selected = c
        g.erase()
        g.clearSelection()
    }

    @Test func reenteredDigitIsOneMove() async {
        let g = Self.game()
        let empties = (0..<81).filter { g.values[$0] == 0 }
        let c = empties[0], other = empties[1]
        g.place(g.solution[c], at: c)
        Self.takeOut(g, c)
        g.place(g.solution[c], at: c)
        Self.takeOut(g, c)
        g.place(g.solution[c], at: c)
        g.place(g.solution[other], at: other)
        #expect(await g.finishedMoves().count == 2)
    }

    @Test func reenteredDigitStaysOneMoveAfterRestore() async {
        let g = Self.game()
        let c = (0..<81).first { g.values[$0] == 0 }!
        g.place(g.solution[c], at: c)
        _ = await g.finishedMoves()
        let restored = Game(record: g.record)
        Self.takeOut(restored, c)
        restored.place(restored.solution[c], at: c)
        #expect(await restored.finishedMoves().count == 1)
    }

    @Test func reportSaysWhatFinishFilled() async {
        let g = Self.game()
        let empties = (0..<81).filter { g.values[$0] == 0 }
        for c in empties.dropLast(10) { g.place(g.solution[c], at: c) }
        g.refreshAutoComplete()
        #expect(g.canAutoComplete)
        await g.autoComplete(animated: false)
        #expect(g.isComplete)
        #expect(g.autoFilled == 10)
        let moves = await g.finishedMoves()
        #expect(moves.count == empties.count - 10)
        let r = SolveReport(g, moves: moves, solverLevel: nil)
        #expect(r.schema == 6)
        #expect(r.autoFilled == 10)
        #expect(r.guided == false)
    }

    /// A move's cell is an index into the report's puzzle, so a shuffle moves it along, for moves
    /// already recorded, saved, or still being worked out.
    @Test func movesKeepTheirCellsThroughShuffles() async {
        let g = Self.game()
        let empties = (0..<81).filter { g.values[$0] == 0 }
        g.place(g.solution[empties[0]], at: empties[0])
        #expect(await g.finishedMoves().map(\.cell) == [empties[0]])
        g.place(g.solution[empties[1]], at: empties[1])
        var rng = SystemRandomNumberGenerator()
        let tr = GridTransform.random(using: &rng), again = GridTransform.random(using: &rng)
        g.shuffle(tr)
        let expected = empties[0...1].map(tr.cell)
        #expect(await g.finishedMoves().map(\.cell) == expected)
        let restored = Game(record: g.record)
        restored.shuffle(again)
        #expect(await restored.finishedMoves().map(\.cell) == expected.map(again.cell))
    }

    @Test func reportSaysTheGameWasGuided() async {
        let g = Self.game()
        g.setGuided(true)
        let r = SolveReport(g, moves: await g.finishedMoves(), solverLevel: nil)
        #expect(r.guided == true)
        #expect(r.autoFilled == 0)
    }
}
