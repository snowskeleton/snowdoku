import SwiftUI

/// Where help is during a game, for players who skip the rules.
struct OnboardingHelpView: View {
    let back: () -> Void
    let next: () -> Void

    var body: some View {
        OnboardingPage(title: "Stuck?", button: "Next", back: back, action: next) {
            GlassSection {
                TileLabel(title: "Hint", subtitle: "Shows your next move, a little at a time.", icon: "lightbulb").glassRow()
                TileLabel(title: "Guide Me", subtitle: "Walks you through the puzzle. It's in the ••• menu.", icon: "hand.point.up.left").glassRow()
            }
        }
    }
}
