import SwiftUI

/// The completion card's optional 1–5 star rating of the puzzle. Collected with the solve report;
/// nothing uses it yet. Tapping another star changes it.
struct RatingStars: View {
    let game: Game
    @Environment(StatsStore.self) private var stats

    var body: some View {
        VStack(spacing: 4) {
            HStack(spacing: 6) {
                ForEach(1...5, id: \.self) { n in
                    Button { stats.recordRating(game, stars: n) } label: {
                        Image(systemName: n <= (game.rating ?? 0) ? "star.fill" : "star")
                            .foregroundStyle(n <= (game.rating ?? 0) ? Color.yellow : Color.secondary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(n == 1 ? "1 star" : "\(n) stars")
                    .accessibilityAddTraits(n == game.rating ? .isSelected : [])
                }
            }
            .font(.title3)
            Text(game.rating == nil ? "Rate this puzzle" : "Thanks!")
                .font(.caption).foregroundStyle(.secondary)
        }
    }
}
