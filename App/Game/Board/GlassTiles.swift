import SwiftUI

/// One box's highlighted cells of one kind as a single piece of tinted glass. Animatable, so when a
/// cell joins or leaves, only that cell grows or shrinks, redrawn every frame. Drawn as a bubble:
/// a lit rim (bright at the top left, fainter at the bottom right), a sheen over its top half and a
/// soft shadow, so its edges read even where they run along the grid lines.
@available(iOS 26, macOS 26, *)
struct GlassTiles: View, Animatable {
    var presence: CellPresence
    let tint: Color
    @Environment(\.colorScheme) private var colorScheme

    nonisolated var animatableData: CellPresence {
        get { presence }
        set { presence = newValue }
    }

    var body: some View {
        let shape = CellTilesShape(presence: presence)
        // White reads much stronger over a black board, so dark mode gets half of it.
        let light = colorScheme == .dark ? 0.5 : 1.0
        Color.clear
            .glassEffect(.regular.tint(tint), in: shape)
            .overlay {
                shape.fill(LinearGradient(stops: [
                    .init(color: .white.opacity(0.45 * light), location: 0),
                    .init(color: .white.opacity(0), location: 0.5),
                ], startPoint: .top, endPoint: .bottom))
                shape.stroke(LinearGradient(stops: [
                    .init(color: .white.opacity(0.9 * light), location: 0),
                    .init(color: .white.opacity(0), location: 0.5),
                    .init(color: .white.opacity(0.45 * light), location: 1),
                ], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 2.5)
                .clipShape(shape)
            }
            .shadow(color: .black.opacity(colorScheme == .dark ? 0.5 : 0.18), radius: 3, y: 1.5)
    }
}
