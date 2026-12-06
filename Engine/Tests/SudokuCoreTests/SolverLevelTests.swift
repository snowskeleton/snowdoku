import Foundation
import Testing
@testable import SudokuCore

@Suite struct SolverLevelTests {
    typealias Move = SolverLevel.Move

    /// A Hard 1 puzzle as move tracking sees it: 48 singles, two pointing moves and one XY-Wing.
    static func hard1(aided: Technique? = nil) -> [Move] {
        var moves = Array(repeating: Move(technique: .hiddenSingleBox), count: 30)
            + Array(repeating: Move(technique: .nakedSingle), count: 18)
            + [Move(technique: .pointing), Move(technique: .pointing), Move(technique: .xyWing)]
        for i in moves.indices where moves[i].technique == aided { moves[i].unaided = false }
        return moves
    }
    static let pace = SolverLevel.referenceSeconds(hard1())

    @Test func referenceTimeFollowsTheMoves() {
        let beginner = Array(repeating: Move(technique: .hiddenSingleBox), count: 50)
        #expect((200...400).contains(SolverLevel.referenceSeconds(beginner)))
        #expect((300...600).contains(Self.pace))
    }

    /// A game counts at the hardest technique found unaided: a hint on the XY-Wing drops it to the
    /// pointing's level, not to nothing.
    @Test func effectiveLevel() {
        #expect(SolverLevel.effectiveLevel(seconds: Self.pace, moves: Self.hard1()) == .hard1)
        #expect(SolverLevel.effectiveLevel(seconds: Self.pace, moves: Self.hard1(aided: .xyWing)) == .easy1)
        #expect(SolverLevel.effectiveLevel(seconds: Self.pace, moves: Self.hard1(aided: .hiddenSingleBox)) == .hard1)
        #expect(SolverLevel.effectiveLevel(seconds: Self.pace * 2.5, moves: Self.hard1()) == nil)
        #expect(SolverLevel.effectiveLevel(seconds: 10, moves: []) == nil)
    }

    @Test func needsThreeCleanSolves() {
        var s = SolverLevel()
        #expect(s.level == nil)
        s.record(seconds: Self.pace, moves: Self.hard1())
        s.record(seconds: Self.pace, moves: Self.hard1())
        #expect(s.level == nil)
        s.record(seconds: Self.pace, moves: Self.hard1(aided: .xyWing))
        #expect(s.level == .easy1)
        s.record(seconds: Self.pace, moves: Self.hard1())
        #expect(s.level == .hard1)
    }

    /// Trying harder puzzles and getting help never lowers the level; it drops only once the clean
    /// solves age out of the window.
    @Test func dropsOnlyAsSolvesAgeOut() {
        var s = SolverLevel()
        for _ in 0..<3 { s.record(seconds: Self.pace, moves: Self.hard1()) }
        for _ in 0..<(SolverLevel.window - 3) {
            s.record(seconds: Self.pace * 3, moves: Self.hard1(aided: .xyWing))
            #expect(s.level == .hard1)
        }
        s.record(seconds: Self.pace, moves: Self.hard1(aided: .xyWing))
        #expect(s.level == .easy1, "two Hard 1 solves left, and one Easy 1")
        #expect(s.recent.count == SolverLevel.window)
    }
}
