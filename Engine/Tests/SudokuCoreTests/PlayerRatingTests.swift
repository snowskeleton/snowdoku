import Foundation
import Testing
@testable import SudokuCore

@Suite struct PlayerRatingTests {
    @Test func valueStaysInRange() {
        #expect(PlayerRating(elo: -10_000, games: 0).value == 1)
        #expect(PlayerRating(elo: 10_000, games: 0).value == 100)
        #expect((1...100).contains(PlayerRating.start.value))
        #expect(PlayerRating(elo: PlayerRating.strength(of: .beginner1), games: 0).value < PlayerRating(elo: PlayerRating.strength(of: .beginner2), games: 0).value)
    }

    @Test func scoreRewardsCleanQuickSolves() {
        let ref = PlayerRating.referenceSeconds(for: .hard1)
        let quick = PlayerRating.score(level: .hard1, seconds: ref / 2, mistakes: 0, hints: 0)
        let onPace = PlayerRating.score(level: .hard1, seconds: ref, mistakes: 0, hints: 0)
        let slow = PlayerRating.score(level: .hard1, seconds: ref * 8, mistakes: 0, hints: 0)
        let hinted = PlayerRating.score(level: .hard1, seconds: ref, mistakes: 0, hints: 2)
        let sloppy = PlayerRating.score(level: .hard1, seconds: ref, mistakes: 3, hints: 0)
        #expect(quick == 0.95)
        #expect(abs(onPace - 0.875) < 1e-9)
        #expect(abs(slow - 0.5) < 1e-9)
        #expect(hinted < onPace && sloppy < onPace)
        #expect(PlayerRating.score(level: .hard1, seconds: ref * 100, mistakes: 9, hints: 9) == 0)
    }

    @Test func harderPuzzlesRaiseItMore() {
        var easy = PlayerRating.start, hard = PlayerRating.start
        easy.record(level: .beginner2, seconds: PlayerRating.referenceSeconds(for: .beginner2), mistakes: 0, hints: 0)
        hard.record(level: .hard2, seconds: PlayerRating.referenceSeconds(for: .hard2), mistakes: 0, hints: 0)
        #expect(hard.elo > easy.elo)
        #expect(easy.games == 1)
    }

    @Test func strugglingLowersIt() {
        var r = PlayerRating(elo: PlayerRating.strength(of: .hard1), games: 30)
        let before = r.elo
        r.record(level: .hard1, seconds: PlayerRating.referenceSeconds(for: .hard1) * 3, mistakes: 2, hints: 3)
        #expect(r.elo < before)
    }

    @Test func kSettles() {
        #expect(PlayerRating(elo: 0, games: 0).k == 160)
        #expect(PlayerRating(elo: 0, games: 200).k < 40)
    }

    /// A player who keeps solving one level cleanly at its pace settles about two levels above it,
    /// and never climbs past three and a half however fast they are.
    @Test func settlesNearThePuzzlesPlayed() {
        var steady = PlayerRating.start, blitz = PlayerRating.start
        for _ in 0..<400 {
            steady.record(level: .medium2, seconds: PlayerRating.referenceSeconds(for: .medium2), mistakes: 0, hints: 0)
            blitz.record(level: .medium2, seconds: 10, mistakes: 0, hints: 0)
        }
        let levelsAbove = { (r: PlayerRating) in (r.elo - PlayerRating.strength(of: .medium2)) / PlayerRating.pointsPerLevel }
        #expect((1.8...2.7).contains(levelsAbove(steady)))
        #expect((3...3.6).contains(levelsAbove(blitz)))
    }
}
