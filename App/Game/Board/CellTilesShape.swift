import SwiftUI

/// Board cells as one glass shape: each present cell is a tile filling its cell, and tiles side by
/// side in the same box join into one piece, square where they meet and rounded on the outside.
/// A cell with partial presence shrinks toward its centre as a rounded bubble of its own, joining
/// its neighbours only as both reach full size, so one cell can come or go while the rest of the shape stays still. Drawn in a board-sized rect.
struct CellTilesShape: Shape {
    var presence: CellPresence
    /// Outer corner radius, as a fraction of a cell.
    var radius: CGFloat = 0.3
    /// The size two neighbouring tiles must both reach before they start to join, as a share of a cell.
    static let joinsFrom = 0.85

    var animatableData: CellPresence {
        get { presence }
        set { presence = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let size = min(rect.width, rect.height) / 9
        // Joined tiles overlap by a hair, so no seam shows where they meet.
        let overlap: CGFloat = 0.5
        var path = Path()
        for c in 0..<81 {
            let p = min(max(presence[c], 0), 1.1)
            guard p > 0.001 else { continue }
            let r = c / 9, col = c % 9
            // Neighbours count only inside the same box: shapes never join across a box line. Two
            // tiles join only as both reach full size, when they meet; until then each is its own
            // rounded bubble.
            func near(_ dr: Int, _ dc: Int) -> CGFloat {
                let nr = r + dr, nc = col + dc
                guard (0..<9).contains(nr), (0..<9).contains(nc), nr / 3 == r / 3, nc / 3 == col / 3 else { return 0 }
                let both = min(presence[nr * 9 + nc], p)
                return CGFloat(min(max((both - Self.joinsFrom) / (1 - Self.joinsFrom), 0), 1))
            }
            let up = near(-1, 0), down = near(1, 0), left = near(0, -1), right = near(0, 1)
            let s = CGFloat(p)
            let w = size * s
            var tile = CGRect(x: rect.minX + (CGFloat(col) + 0.5) * size - w / 2,
                              y: rect.minY + (CGFloat(r) + 0.5) * size - w / 2, width: w, height: w)
            tile.origin.x -= overlap * left; tile.size.width += overlap * (left + right)
            tile.origin.y -= overlap * up; tile.size.height += overlap * (up + down)
            // A corner is rounded only where neither side has a neighbour; on a joined side it's square.
            let full = radius * w
            path.addRoundedRect(in: tile, cornerRadii: RectangleCornerRadii(
                topLeading: full * (1 - max(up, left)),
                bottomLeading: full * (1 - max(down, left)),
                bottomTrailing: full * (1 - max(down, right)),
                topTrailing: full * (1 - max(up, right))), style: .continuous)
        }
        return path
    }
}
