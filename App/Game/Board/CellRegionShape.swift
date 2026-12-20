import SwiftUI

/// The outline of a group of board cells as one rounded shape: cells that share a side join into a
/// single rectilinear outline (holes included), inset a little from the grid, with outer corners
/// rounded and inner corners nearly square, so no curve spills into an empty neighbour. Cells that only touch at a corner stay apart. Drawn in a board-sized rect.
struct CellRegionShape: Shape {
    let cells: Set<Int>
    /// Gap from the grid line, as a fraction of a cell (none: the glass fills its cells).
    var inset: CGFloat = 0
    /// Corner radius, as a fraction of a cell.
    var radius: CGFloat = 0.3
    /// Inner (concave) corner radius, as a fraction of a cell.
    var innerRadius: CGFloat = 0.06

    func path(in rect: CGRect) -> Path {
        let size = min(rect.width, rect.height) / 9
        var path = Path()
        for loop in Self.loops(cells) {
            let pts = loop.indices.map { i -> CGPoint in
                let p = loop[i], prev = loop[(i + loop.count - 1) % loop.count], next = loop[(i + 1) % loop.count]
                // Each side moves inward by the inset; interior is on the right of travel (y down).
                let nIn = normal(from: prev, to: p), nOut = normal(from: p, to: next)
                return CGPoint(x: rect.minX + CGFloat(p.x) * size + (nIn.x + nOut.x) * inset * size,
                               y: rect.minY + CGFloat(p.y) * size + (nIn.y + nOut.y) * inset * size)
            }
            let n = pts.count
            func mid(_ a: CGPoint, _ b: CGPoint) -> CGPoint { CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2) }
            func len(_ a: CGPoint, _ b: CGPoint) -> CGFloat { hypot(b.x - a.x, b.y - a.y) }
            path.move(to: mid(pts[n - 1], pts[0]))
            for i in 0..<n {
                let prev = pts[(i + n - 1) % n], p = pts[i], next = pts[(i + 1) % n]
                // Interior on the right: a right turn is an outer corner, a left turn an inner one.
                let turn = (p.x - prev.x) * (next.y - p.y) - (p.y - prev.y) * (next.x - p.x)
                let r = min((turn > 0 ? radius : innerRadius) * size, len(prev, p) / 2, len(p, next) / 2)
                path.addArc(tangent1End: p, tangent2End: next, radius: r)
            }
            path.closeSubpath()
        }
        return path
    }

    private func normal(from a: GridPoint, to b: GridPoint) -> CGPoint {
        let dx = CGFloat((b.x - a.x).signum()), dy = CGFloat((b.y - a.y).signum())
        return CGPoint(x: -dy, y: dx)
    }

    struct GridPoint: Hashable { var x: Int, y: Int }

    /// The region's boundary as closed loops of corner points (grid coordinates), interior on the right.
    static func loops(_ cells: Set<Int>) -> [[GridPoint]] {
        typealias Edge = (from: GridPoint, to: GridPoint)
        var edges: [Edge] = []
        for c in cells {
            let r = c / 9, col = c % 9
            let tl = GridPoint(x: col, y: r), tr = GridPoint(x: col + 1, y: r)
            let br = GridPoint(x: col + 1, y: r + 1), bl = GridPoint(x: col, y: r + 1)
            if r == 0 || !cells.contains(c - 9) { edges.append((tl, tr)) }
            if col == 8 || !cells.contains(c + 1) { edges.append((tr, br)) }
            if r == 8 || !cells.contains(c + 9) { edges.append((br, bl)) }
            if col == 0 || !cells.contains(c - 1) { edges.append((bl, tl)) }
        }
        var starting: [GridPoint: [Int]] = [:]
        for (i, e) in edges.enumerated() { starting[e.from, default: []].append(i) }
        var used = Array(repeating: false, count: edges.count)
        var loops: [[GridPoint]] = []
        for first in edges.indices where !used[first] {
            var corners: [GridPoint] = []
            var i = first
            while !used[i] {
                used[i] = true
                let e = edges[i]
                let d = (e.to.x - e.from.x, e.to.y - e.from.y)
                let options = starting[e.to, default: []].filter { !used[$0] || $0 == first }
                // Where two cells meet only at a corner, turn right, so they stay separate.
                let right = (-d.1, d.0)
                let pick = options.first { o in
                    let n = edges[o]; return (n.to.x - n.from.x, n.to.y - n.from.y) == right
                } ?? options.first
                guard let next = pick else { break }
                let nd = (edges[next].to.x - edges[next].from.x, edges[next].to.y - edges[next].from.y)
                if nd != d { corners.append(e.to) }
                i = next
            }
            if corners.count >= 4 { loops.append(corners) }
        }
        return loops
    }
}
