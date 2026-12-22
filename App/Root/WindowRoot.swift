import SwiftUI

/// A window's root: makes the window's `GameStore` once and hands it to `RootView`.
///
/// `SnowdokuApp.body` makes this view again whenever it re-runs (appearance, a gift notice). A store made
/// in an initializer would be built again each time, decoding every saved game and rebuilding a `Game`,
/// only for `@State` to throw it away; worse, that runs while the app's body is being tracked, so a
/// thrown-away game changing itself later (a tutorial arming its digit) re-ran the body, forever.
struct WindowRoot: View {
    let stats: StatsStore
    let campaign: CampaignProgress
    @State private var box = GameStoreBox()

    var body: some View {
        RootView(store: box.store(stats: stats, campaign: campaign))
    }
}
