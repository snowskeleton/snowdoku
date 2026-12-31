import SwiftUI

/// Board cells as one glass shape: each present cell is a tile a hair inside its cell, and tiles side
/// by side in the same box join into one piece, square where they meet and rounded on the outside,
/// inner corners included. A cell with partial presence shrinks toward its centre as a rounded
/// bubble of its own, joining its neighbours only as both reach full size, so one cell can come or
/// go while the rest of the shape stays still. Drawn in a board-sized rect. The path is one merged
/// outline (no overlapping tiles), so it can be stroked as well as filled.
struct CellTilesShape: Shape {
    var presence: CellPresence
    /// Outer corner radius, as a fraction of a cell.
    var radius: CGFloat = 0.27
    /// Inner (concave) corner radius, as a fraction of a cell.
    var innerRadius: CGFloat = 0.22
    /// Gap kept between a tile's free edges and its cell's edges, in points, so the glass's edge
    /// stands clear of the grid lines.
    var inset: CGFloat = 1.5
    /// Whether tiles side by side join into one piece; off, each stays a bubble of its own.
    var joins = true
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
        // Inner corners: the bit of tile poking into the corner, and the curve that replaces it.
        var notches = Path(), fillets = Path()
        // Whether any two tiles touch. Until then (cells growing or shrinking on their own) the tiles
        // stand apart, and the path needs none of the merging below.
        var joined = false
        for c in 0..<81 {
            let p = min(max(presence[c], 0), 1.1)
            guard p > 0.001 else { continue }
            let r = c / 9, col = c % 9
            // Neighbours count only inside the same box: shapes never join across a box line. Two
            // tiles join only as both reach full size, when they meet; until then each is its own
            // rounded bubble.
            func near(_ dr: Int, _ dc: Int) -> CGFloat {
                let nr = r + dr, nc = col + dc
                guard joins, (0..<9).contains(nr), (0..<9).contains(nc), nr / 3 == r / 3, nc / 3 == col / 3 else { return 0 }
                let both = min(presence[nr * 9 + nc], p)
                return CGFloat(min(max((both - Self.joinsFrom) / (1 - Self.joinsFrom), 0), 1))
            }
            let up = near(-1, 0), down = near(1, 0), left = near(0, -1), right = near(0, 1)
            if up + down + left + right > 0 { joined = true }
            let w = size * CGFloat(p)
            var tile = CGRect(x: rect.minX + (CGFloat(col) + 0.5) * size - w / 2,
                              y: rect.minY + (CGFloat(r) + 0.5) * size - w / 2, width: w, height: w)
            tile.origin.x -= overlap * left; tile.size.width += overlap * (left + right)
            tile.origin.y -= overlap * up; tile.size.height += overlap * (up + down)
            // Free sides stand back from the cell's edge; joined sides reach it.
            tile.origin.x += inset * (1 - left); tile.size.width -= inset * (2 - left - right)
            tile.origin.y += inset * (1 - up); tile.size.height -= inset * (2 - up - down)
            // Smaller than its insets, a tile is gone. Read the stored size: `tile.width` is never
            // negative, so a tile turned inside out would pass, growing again as its cell shrinks.
            guard tile.size.width > 0, tile.size.height > 0 else { continue }
            // A corner is rounded only where neither side has a neighbour; on a joined side it's square.
            let full = radius * w
            path.addRoundedRect(in: tile, cornerRadii: RectangleCornerRadii(
                topLeading: full * (1 - max(up, left)),
                bottomLeading: full * (1 - max(down, left)),
                bottomTrailing: full * (1 - max(down, right)),
                topTrailing: full * (1 - max(up, right))), style: .continuous)

            // A corner joined on both sides but not across the diagonal is an inner corner: this
            // tile reaches the cell's corner while both neighbours stand back from it, leaving a
            // square step. Cut the step off and round the corner instead.
            for (dr, dc) in [(-1, -1), (-1, 1), (1, -1), (1, 1)] {
                let across = near(dr, dc)
                let amount = min(near(dr, 0), near(0, dc)) * (1 - across)
                guard amount > 0.001 else { continue }
                let sx = CGFloat(dc), sy = CGFloat(dr)
                let corner = CGPoint(x: rect.minX + (CGFloat(col) + (dc > 0 ? 1 : 0)) * size,
                                     y: rect.minY + (CGFloat(r) + (dr > 0 ? 1 : 0)) * size)
                let depth = inset * (1 - across)
                let inner = CGPoint(x: corner.x - sx * depth, y: corner.y - sy * depth)
                let reach = depth + 2 * overlap
                notches.addRect(CGRect(x: min(inner.x, inner.x + sx * reach), y: min(inner.y, inner.y + sy * reach),
                                       width: reach, height: reach))
                let f = innerRadius * size * amount
                guard f > 0.01 else { continue }
                // The curve's piece reaches a point back into the tiles, so it merges with them
                // into one outline; flush with their edges, it stays a separate piece with a seam.
                let back: CGFloat = 1
                let from = CGPoint(x: inner.x - sx * back, y: inner.y - sy * back)
                let square = CGRect(x: min(from.x, from.x + sx * (f + back)), y: min(from.y, from.y + sy * (f + back)),
                                    width: f + back, height: f + back)
                let centre = CGPoint(x: inner.x + sx * f, y: inner.y + sy * f)
                fillets.addPath(Path(square).subtracting(
                    Path(ellipseIn: CGRect(x: centre.x - f, y: centre.y - f, width: 2 * f, height: 2 * f))))
            }
        }
        guard joined else { return path }
        let merged = notches.isEmpty ? path.normalized(eoFill: false) : path.subtracting(notches).union(fillets)
        return Self.withoutEmptyLines(merged)
    }

    /// The path without the zero-length lines the merging leaves where pieces meet: each puts a
    /// kink in the rim's stroke.
    static func withoutEmptyLines(_ path: Path) -> Path {
        var clean = Path(), last = CGPoint.zero
        path.forEach { element in
            switch element {
            case .move(let p): clean.move(to: p); last = p
            case .line(let p):
                guard hypot(p.x - last.x, p.y - last.y) > 0.01 else { return }
                clean.addLine(to: p); last = p
            case .quadCurve(let p, let c): clean.addQuadCurve(to: p, control: c); last = p
            case .curve(let p, let c1, let c2): clean.addCurve(to: p, control1: c1, control2: c2); last = p
            case .closeSubpath: clean.closeSubpath()
            }
        }
        return clean
    }
}
