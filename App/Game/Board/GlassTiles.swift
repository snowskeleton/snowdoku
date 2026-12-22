import SwiftUI

/// One box's highlighted cells of one kind as a single piece of tinted glass. Animatable, so when a
/// cell joins or leaves, only that cell grows or shrinks, redrawn every frame. As the whole piece
/// comes or goes (`GlassGrow`), every cell grows from or shrinks to its own centre.
@available(iOS 26, macOS 26, *)
struct GlassTiles: View, Animatable {
    var presence: CellPresence
    let tint: Color
    @Environment(\.glassGrow) private var grow

    nonisolated var animatableData: CellPresence {
        get { presence }
        set { presence = newValue }
    }

    var body: some View {
        var shown = presence
        if grow != 1 { shown.scale(by: grow) }
        return Color.clear.glassEffect(.regular.tint(tint), in: CellTilesShape(presence: shown))
    }
}

extension EnvironmentValues {
    /// How grown the glass pieces below are, 0 (each cell a point at its centre) to 1 (full).
    @Entry var glassGrow: Double = 1
}

/// A transition step for `GlassTiles`: animates `glassGrow`, so cells grow from their own centres
/// and join their neighbours as they reach full size, instead of the piece scaling as one.
struct GlassGrow: ViewModifier, Animatable {
    var amount: Double

    nonisolated var animatableData: Double {
        get { amount }
        set { amount = newValue }
    }

    func body(content: Content) -> some View {
        content.environment(\.glassGrow, amount)
    }
}
