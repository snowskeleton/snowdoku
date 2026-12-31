import SwiftUI

/// One box's highlighted cells of one kind as a single piece of tinted glass. Animatable, so when a
/// cell joins or leaves, only that cell grows or shrinks, redrawn every frame. Drawn as a bubble:
/// a lit rim (bright at the top left, fainter at the bottom right), a sheen over its top half and a
/// soft shadow, so its edges read even where they run along the grid lines.
@available(iOS 26, macOS 26, *)
struct GlassTiles: View, Animatable {
    var presence: CellPresence
    let tint: Color
    /// The board's side: the piece is drawn in a board-sized square at the origin.
    let side: CGFloat

    nonisolated var animatableData: CellPresence {
        get { presence }
        set { presence = newValue }
    }

    var body: some View {
        GlassPiece(path: CellTilesShape(presence: presence).path(in: CGRect(x: 0, y: 0, width: side, height: side)), tint: tint)
    }
}

/// A path as tinted glass, with the bubble's rim, sheen and shadow (`GlassTiles`).
@available(iOS 26, macOS 26, *)
struct GlassPiece: View {
    /// Worked out once per frame and shared by the glass, sheen, rim and clip, which would each
    /// work it out again (with its path merging) from a `CellTilesShape`.
    let path: Path
    let tint: Color
    /// How heavy the rim and shadow are: 1 for bubbles the size of a cell.
    var weight: CGFloat = 1
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let shape = FixedShape(path: path)
        // White reads much stronger over a black board, so dark mode gets half of it.
        let light = colorScheme == .dark ? 0.5 : 1.0
        Color.clear
            .glassEffect(.regular.tint(tint), in: shape)
            .overlay {
                // Drawn on the GPU in one pass. Without it the sheen and rim are rasterized on the CPU,
                // a board-sized bitmap each, every frame a piece changes.
                ZStack {
                    shape.fill(LinearGradient(stops: [
                        .init(color: .white.opacity(0.45 * light), location: 0),
                        .init(color: .white.opacity(0), location: 0.5),
                    ], startPoint: .top, endPoint: .bottom))
                    shape.stroke(LinearGradient(stops: [
                        .init(color: .white.opacity(0.9 * light), location: 0),
                        .init(color: .white.opacity(0), location: 0.5),
                        .init(color: .white.opacity(0.45 * light), location: 1),
                    ], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 2.5 * weight)
                    .clipShape(shape)
                }
                .drawingGroup()
            }
            .shadow(color: .black.opacity(colorScheme == .dark ? 0.5 : 0.18), radius: 3 * weight, y: 1.5 * weight)
    }
}

/// A path already worked out, as a shape.
private struct FixedShape: Shape {
    let path: Path
    func path(in rect: CGRect) -> Path { path }
}
