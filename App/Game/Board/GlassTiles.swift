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
    @Environment(\.colorScheme) private var colorScheme

    nonisolated var animatableData: CellPresence {
        get { presence }
        set { presence = newValue }
    }

    var body: some View {
        // Worked out once per frame and shared by the glass, sheen, rim and clip, which would each
        // work it out again (with its path merging) from a `CellTilesShape`.
        let shape = FixedShape(path: CellTilesShape(presence: presence).path(in: CGRect(x: 0, y: 0, width: side, height: side)))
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
                    ], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 2.5)
                    .clipShape(shape)
                }
                .drawingGroup()
            }
            .shadow(color: .black.opacity(colorScheme == .dark ? 0.5 : 0.18), radius: 3, y: 1.5)
            // The system's glass animates its own way out when its shape goes empty, leaving a speck
            // that drifts off the last cell. So a piece fades out over the last of its shrinking
            // and is gone by then. A piece that keeps any full cell stays opaque.
            .opacity(min(max(presence.values.max() ?? 0, 0) / Self.fadesBelow, 1))
    }

    /// The size, as a share of a cell, below which a piece's largest cell fades it out.
    static let fadesBelow = 0.3
}

/// A path already worked out, as a shape.
private struct FixedShape: Shape {
    let path: Path
    func path(in rect: CGRect) -> Path { path }
}
