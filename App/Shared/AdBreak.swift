import Foundation

/// The moments between puzzles where a full-screen ad may go (`FullScreenAds`, iOS only). Each returns once
/// the ad is closed, or at once when there's none, so the next puzzle's clock never runs under an ad.
@MainActor
enum AdBreak {
    /// The player moves on from a finished puzzle or drill.
    static func movingOn(from game: Game) async {
        #if os(iOS)
        // Lesson questions have no ads.
        if !game.isTutorial { await FullScreenAds.shared.show(.finished) }
        #endif
    }

    /// The player left the board. An unfinished puzzle counts only after a minute, not when it was just opened.
    static func leaving(_ game: Game?) {
        #if os(iOS)
        guard let game, !game.isTutorial else { return }
        let finished = game.isComplete || game.drillState == .found
        guard finished || game.elapsed() >= 60 else { return }
        Task { await FullScreenAds.shared.show(finished ? .finished : .left) }
        #endif
    }
}
