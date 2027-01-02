import SwiftUI

/// One box's highlighted cells of one kind as a single piece of tinted glass, or the light on it. Animatable,
/// so when a cell joins or leaves, only that cell grows or shrinks, redrawn every frame.
@available(iOS 26, macOS 26, *)
struct GlassTiles: View, Animatable {
    /// What to draw. The light goes in a layer of its own over every piece's glass (`GlassHighlights`).
    enum Part {
        case glass(Color)
        case light
    }

    var presence: CellPresence
    let part: Part
    /// The board's side: the piece is drawn in a board-sized square at the origin.
    let side: CGFloat

    nonisolated var animatableData: CellPresence {
        get { presence }
        set { presence = newValue }
    }

    var body: some View {
        let path = CellTilesShape(presence: presence).path(in: CGRect(x: 0, y: 0, width: side, height: side))
        // Glass with nothing in it costs as much to draw as a full piece.
        if !path.isEmpty {
            Group {
                switch part {
                case .glass(let tint): GlassPiece(path: path, tint: tint)
                case .light: GlassLight(path: path)
                }
            }
            // The cells grow and shrink; the piece doesn't also fade.
            .transition(.identity)
        }
    }
}

/// A path as tinted glass with a soft shadow. With `GlassLight` over it, it's a bubble.
@available(iOS 26, macOS 26, *)
struct GlassPiece: View {
    /// Worked out once per frame, as it takes merging paths.
    let path: Path
    let tint: Color
    /// How heavy the shadow is: 1 for bubbles the size of a cell.
    var weight: CGFloat = 1
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Color.clear
            .glassEffect(.regular.tint(tint), in: FixedShape(path: path))
            .shadow(color: .black.opacity(colorScheme == .dark ? 0.5 : 0.18), radius: 3 * weight, y: 1.5 * weight)
    }
}

/// The light on a piece of glass: a rim (bright at the top left, fainter at the bottom right) and a sheen
/// over its top half, so its edges read even where they run along the grid lines. Put it in a `drawingGroup`,
/// one for all the pieces there are: on its own it's rasterized on the CPU, a board-sized bitmap every frame.
struct GlassLight: View {
    let path: Path
    /// How heavy the rim is: 1 for bubbles the size of a cell.
    var weight: CGFloat = 1
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let shape = FixedShape(path: path)
        // White reads much stronger over a black board, so dark mode gets half of it.
        let light = colorScheme == .dark ? 0.5 : 1.0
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
    }
}

/// A path already worked out, as a shape.
private struct FixedShape: Shape {
    let path: Path
    func path(in rect: CGRect) -> Path { path }
}
