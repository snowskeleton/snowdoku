import Foundation
import Testing
@testable import SudokuCore

@Suite struct PlayerRatingTests {
    typealias Move = PlayerRating.Move

    /// A Hard 1 puzzle as move tracking sees it: 48 singles, two pointing moves and one XY-Wing.
    static func hard1(hintOn hinted: Technique? = nil, hintLevel: Int = HintLevel.answer.rawValue) -> [Move] {
        var moves = Array(repeating: Move(technique: .hiddenSingleBox), count: 30)
            + Array(repeating: Move(technique: .nakedSingle), count: 18)
            + [Move(technique: .pointing), Move(technique: .pointing), Move(technique: .xyWing)]
        if let hinted, let i = moves.firstIndex(where: { $0.technique == hinted }) { moves[i].hintLevel = hintLevel }
        return moves
    }

    @Test func strengthAndStart() {
        #expect(PlayerRating.strength(of: .beginner1) == 600)
        #expect(PlayerRating.strength(of: .impossible) == 2600)
        #expect(PlayerRating.start.value == 1000)
    }

    /// The reference time follows the puzzle's moves, not its level: a few minutes either way.
    @Test func referenceTimeFollowsTheMoves() {
        let beginner = Array(repeating: Move(technique: .hiddenSingleBox), count: 50)
        let hard = PlayerRating.referenceSeconds(Self.hard1())
        #expect((200...400).contains(PlayerRating.referenceSeconds(beginner)))
        #expect((300...600).contains(hard))
        #expect(hard > PlayerRating.referenceSeconds(beginner))
    }

    /// A hint on the one hard move gives away most of the puzzle; a hint on a single, almost none.
    @Test func hintsCostWhatTheyGaveAway() {
        #expect(PlayerRating.credit(Self.hard1()) == 1)
        #expect(PlayerRating.credit(Self.hard1(hintOn: .xyWing)) < 0.2)
        #expect(PlayerRating.credit(Self.hard1(hintOn: .xyWing, hintLevel: HintLevel.nudge.rawValue)) < 0.7)
        #expect(PlayerRating.credit(Self.hard1(hintOn: .hiddenSingleBox)) > 0.99)
    }

    @Test func scoreIsADrawAtThePuzzlesPace() {
        let moves = Self.hard1()
        let ref = PlayerRating.referenceSeconds(moves)
        #expect(abs(PlayerRating.score(seconds: ref, moves: moves, mistakes: 0, hints: 0) - 0.5) < 1e-9)
        #expect(abs(PlayerRating.score(seconds: ref / 2, moves: moves, mistakes: 0, hints: 0) - 0.75) < 1e-9)
        #expect(abs(PlayerRating.score(seconds: ref * 2, moves: moves, mistakes: 0, hints: 0) - 0.25) < 1e-9)
        #expect(PlayerRating.score(seconds: 1, moves: moves, mistakes: 0, hints: 0) == 0.95)
        #expect(PlayerRating.score(seconds: ref, moves: moves, mistakes: 2, hints: 0) < 0.5)
    }

    /// A clean solve of a Hard 1 puzzle at its pace leaves a Hard 1 player where they are; the same
    /// solve with the XY-Wing hinted drops them.
    @Test func aHintOnTheHardMoveLosesTheMatch() {
        let moves = Self.hard1(), ref = PlayerRating.referenceSeconds(moves)
        var clean = PlayerRating(elo: PlayerRating.strength(of: .hard1), games: 50), hinted = clean
        clean.record(level: .hard1, seconds: ref, moves: moves, mistakes: 0, hints: 0)
        hinted.record(level: .hard1, seconds: ref, moves: Self.hard1(hintOn: .xyWing), mistakes: 0, hints: 1)
        #expect(abs(clean.elo - PlayerRating.strength(of: .hard1)) < 1e-9)
        #expect(hinted.elo < clean.elo - 10)
        #expect(clean.games == 51)
    }

    /// Solving a puzzle far above you at all, slowly but without hints, still raises the rating.
    @Test func aSlowCleanSolveFarAboveYouStillCounts() {
        var r = PlayerRating.start
        let moves = Self.hard1()
        r.record(level: .hard1, seconds: PlayerRating.referenceSeconds(moves) * 3, moves: moves, mistakes: 0, hints: 0)
        #expect(r.elo > PlayerRating.start.elo)
    }

    @Test func kSettles() {
        #expect(PlayerRating(elo: 0, games: 0).k == 160)
        #expect(PlayerRating(elo: 0, games: 200).k < 40)
    }

    /// Twice the puzzles' pace settles about two levels above them, and no pace past about five.
    @Test func settlesNearThePuzzlesPlayed() {
        var quick = PlayerRating.start, blitz = PlayerRating.start
        let moves = Self.hard1(), ref = PlayerRating.referenceSeconds(moves)
        for _ in 0..<400 {
            quick.record(level: .hard1, seconds: ref / 2, moves: moves, mistakes: 0, hints: 0)
            blitz.record(level: .hard1, seconds: 5, moves: moves, mistakes: 0, hints: 0)
        }
        let levelsAbove = { (r: PlayerRating) in (r.elo - PlayerRating.strength(of: .hard1)) / PlayerRating.pointsPerLevel }
        #expect((1.6...2.2).contains(levelsAbove(quick)))
        #expect((4.5...5.5).contains(levelsAbove(blitz)))
    }
}
