import Foundation
import Testing
import SudokuCore
@testable import Snowdoku

/// On the hardest puzzles, working out a hint or the guide's next move takes long enough that it happens in
/// the background (`Game.plan`).
@MainActor @Suite(.serialized) struct PlanningGameTests {
    /// An Impossible puzzle at a point where the planner has to search: every single and pair is done.
    static func stuck() throws -> Game {
        UserDefaults.standard.setVolatileDomain(["smartEntry": false, "autoRemoveNotes": true, "delayMistakes": false,
                                                 "padLayout": "twoPads", "dragNotes": true], forName: UserDefaults.argumentDomain)
        for _ in 0..<50 {
            let game = Game(try #require(PuzzleBank.random(.impossible)))
            for _ in 0..<300 {
                game.requestHint()
                if game.isPlanning { return game }
                while game.hint?.level != .answer { game.requestHint() }
                game.applyHint()
            }
        }
        throw Stuck()
    }
    struct Stuck: Error {}

    @Test func aHintArrivesOnceItsWorkedOut() async throws {
        let game = try Self.stuck(), before = game.hintsUsed
        #expect(game.hint == nil)
        game.requestHint()
        #expect(game.hintsUsed == before, "pressing again while it's worked out asks for nothing more")
        await game.planned()
        #expect(!game.isPlanning && game.hint?.level == .nudge && game.hintsUsed == before + 1)
    }

    @Test func aMoveDropsTheHintBeingWorkedOut() async throws {
        let game = try Self.stuck(), before = game.hintsUsed
        let c = try #require(game.values.firstIndex(of: 0))
        game.place(game.solution[c], at: c)
        #expect(!game.isPlanning)
        await game.planned()
        #expect(game.hint == nil && game.hintsUsed == before, "it was for a board that's gone")
    }

    @Test func theGuideWaitsForItsMove() async throws {
        let game = try Self.stuck()
        game.setGuided(true)
        var searches = 0
        while searches < 5, !game.isComplete {
            if game.isPlanning {
                searches += 1
                #expect(game.guidedMove == nil, "the last move is done, so nothing points at it")
                await game.planned()
            }
            #expect(game.guidedMove != nil && game.guidedMove?.items == game.guideCardMove?.items)
            GuidedGameTests.step(game)
        }
        game.setGuided(false)
        #expect(!game.isPlanning && game.guidedMove == nil && game.guideCardMove == nil)
    }
}
