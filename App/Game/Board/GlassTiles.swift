import SwiftUI

/// One box's highlighted cells of one kind as a single piece of tinted glass. Animatable, so when a
/// cell joins or leaves, only that cell grows or shrinks, redrawn every frame.
@available(iOS 26, macOS 26, *)
struct GlassTiles: View, Animatable {
    var presence: CellPresence
    let tint: Color

    nonisolated var animatableData: CellPresence {
        get { presence }
        set { presence = newValue }
    }

    var body: some View {
        Color.clear.glassEffect(.regular.tint(tint), in: CellTilesShape(presence: presence))
    }
}
