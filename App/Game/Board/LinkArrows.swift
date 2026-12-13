import SwiftUI
import SudokuCore

/// A chain's links drawn over the board, from candidate to candidate: solid for a strong link
/// (one of the two must be true), dashed for a weak one (they can't both be). A grouped node is
/// drawn from the middle of its candidates.
struct LinkArrows: View {
    let links: [ChainLink]
    /// One cell's side.
    let cell: CGFloat

    var body: some View {
        Canvas { context, _ in
            let color = Color.orange
            for link in links {
                guard let from = center(link.from), let to = center(link.to) else { continue }
                let dx = to.x - from.x, dy = to.y - from.y
                let length = hypot(dx, dy)
                guard length > 1 else { continue }
                // Stop short of the notes at both ends, so the digits stay readable.
                let inset = min(cell * 0.17, length / 3)
                let ux = dx / length, uy = dy / length
                let a = CGPoint(x: from.x + ux * inset, y: from.y + uy * inset)
                let b = CGPoint(x: to.x - ux * inset, y: to.y - uy * inset)
                var line = Path()
                line.move(to: a)
                line.addLine(to: b)
                let width = max(1.5, cell * 0.045)
                context.stroke(line, with: .color(color),
                               style: StrokeStyle(lineWidth: width, lineCap: .round, dash: link.isStrong ? [] : [width * 2.5, width * 2]))
                // The arrowhead.
                let head = max(5, cell * 0.14)
                var tip = Path()
                tip.move(to: b)
                tip.addLine(to: CGPoint(x: b.x - ux * head - uy * head * 0.55, y: b.y - uy * head + ux * head * 0.55))
                tip.addLine(to: CGPoint(x: b.x - ux * head + uy * head * 0.55, y: b.y - uy * head - ux * head * 0.55))
                tip.closeSubpath()
                context.fill(tip, with: .color(color))
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// Where a node's candidates sit in their notes grids (1 top left … 9 bottom right), averaged.
    func center(_ node: [Candidate]) -> CGPoint? {
        guard !node.isEmpty else { return nil }
        let points = node.map { c in
            CGPoint(x: CGFloat(c.cell % 9) * cell + (CGFloat((c.digit - 1) % 3) + 0.5) * cell / 3,
                    y: CGFloat(c.cell / 9) * cell + (CGFloat((c.digit - 1) / 3) + 0.5) * cell / 3)
        }
        return CGPoint(x: points.map(\.x).reduce(0, +) / CGFloat(points.count),
                       y: points.map(\.y).reduce(0, +) / CGFloat(points.count))
    }
}
