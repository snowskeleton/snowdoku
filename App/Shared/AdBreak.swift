import Foundation

/// Where a full-screen ad may go (`FullScreenAds`, iOS only): once a puzzle is completed and the player moves on.
/// Never after a drill's move or a puzzle left unfinished.
@MainActor
enum AdBreak {
    /// Returns once the ad is closed, or at once when there's none, so the next puzzle's clock never runs under it.
    static func movingOn(from game: Game?) async {
        #if os(iOS)
        // Lesson questions have no ads.
        guard let game, game.isComplete, !game.isTutorial else { return }
        await FullScreenAds.shared.show()
        #endif
    }
}
