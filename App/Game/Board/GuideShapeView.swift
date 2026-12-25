import SwiftUI
import SudokuCore

/// Guided mode's technique shapes (`GuideMove.shape`): a wing, a fish, a kite, a pair. The pattern's
/// cells are framed in one color and joined where they hold each other (a pivot to its wings, a
/// fish's corners along its base lines). Then arrows in a second color run from each cell that
/// might hold the digit to every cell it comes out of, so the arrows meet there.
struct GuideShapeView: View {
    let shape: GuideShape
    /// Per cell, whether it holds a digit or notes: lines leave a gap over them.
    let occupied: [Bool]
    let cell: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var progress = 0.0

    nonisolated static let coreColor = Color.orange
    nonisolated static let endColor = Color.teal

    var body: some View {
        ShapeCanvas(shape: shape, occupied: occupied, cell: cell, progress: progress)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .onAppear {
                if reduceMotion {
                    progress = 2
                } else {
                    withAnimation(.easeInOut(duration: 1.4).delay(0.15)) { progress = 2 }
                }
            }
    }

    /// The pattern's notes in their tones' colors, for `NotesView`.
    nonisolated static func notes(_ shape: GuideShape) -> [Candidate: [Color]] {
        shape.notes.mapValues { [$0 == .core ? coreColor : endColor] }
    }
}

/// The drawing at `progress`: the frames and joins over 0–1, the arrows over 1–2.
private struct ShapeCanvas: View, Animatable {
    let shape: GuideShape
    let occupied: [Bool]
    let cell: CGFloat
    var progress: Double

    nonisolated var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    var width: CGFloat { max(2, cell * 0.07) }

    var body: some View {
        Canvas { context, _ in
            let first = min(max(progress, 0), 1), second = min(max(progress - 1, 0), 1)
            for c in shape.core { frame(c, color: GuideShapeView.coreColor, alpha: min(first * 3, 1), in: &context) }
            for j in shape.joins {
                line(j.from, j.to, f: first, color: GuideShapeView.coreColor, arrow: false, dashed: j.weak, in: &context)
            }
            for c in shape.ends { frame(c, color: GuideShapeView.endColor, alpha: min(max(first * 3 - 2, 0), 1), in: &context) }
            for a in shape.arrows {
                line(a.from, a.to, f: second, color: GuideShapeView.endColor, arrow: true, in: &context)
            }
        }
    }

    func center(_ c: Int) -> CGPoint {
        CGPoint(x: (CGFloat(c % 9) + 0.5) * cell, y: (CGFloat(c / 9) + 0.5) * cell)
    }

    func rect(_ c: Int) -> CGRect {
        CGRect(x: CGFloat(c % 9) * cell, y: CGFloat(c / 9) * cell, width: cell, height: cell)
    }

    func frame(_ c: Int, color: Color, alpha: Double, in context: inout GraphicsContext) {
        guard alpha > 0 else { return }
        let r = rect(c).insetBy(dx: cell * 0.04, dy: cell * 0.04)
        context.stroke(Path(roundedRect: r, cornerRadius: cell * 0.12), with: .color(color.opacity(alpha)),
                       style: StrokeStyle(lineWidth: width * 0.9))
    }

    /// A line from cell `a`'s frame to cell `b`'s, drawn to fraction `f`, with gaps over the cells
    /// it passes that hold something. An arrow ends in a head at `b`.
    func line(_ a: Int, _ b: Int, f: Double, color: Color, arrow: Bool, dashed: Bool = false, in context: inout GraphicsContext) {
        guard f > 0 else { return }
        let pa = center(a), pb = center(b)
        let length = hypot(pb.x - pa.x, pb.y - pa.y)
        guard length > 0 else { return }
        let ux = (pb.x - pa.x) / length, uy = (pb.y - pa.y) / length
        // From frame to frame: the distance from a cell's centre to its border along the line.
        let edge = cell * 0.46 / max(abs(ux), abs(uy))
        let total = length - 2 * edge
        guard total > 0 else { return }
        let reach = total * f
        func point(_ t: CGFloat) -> CGPoint { CGPoint(x: pa.x + ux * (edge + t), y: pa.y + uy * (edge + t)) }
        func cellAt(_ p: CGPoint) -> Int? {
            let col = Int(p.x / cell), row = Int(p.y / cell)
            return (0..<9).contains(col) && (0..<9).contains(row) ? row * 9 + col : nil
        }
        // Drawn in runs, skipping the parts over cells in between that hold digits or notes.
        var path = Path()
        let step = cell / 24
        var t: CGFloat = 0
        var drawing = false
        while t <= reach {
            let p = point(t)
            let c = cellAt(p)
            let inner = rect(c ?? a).insetBy(dx: cell * 0.12, dy: cell * 0.12)
            let hidden = c.map { $0 != a && $0 != b && occupied[$0] && inner.contains(p) } ?? false
            if hidden {
                drawing = false
            } else if drawing {
                path.addLine(to: p)
            } else {
                path.move(to: p)
                drawing = true
            }
            t += step
        }
        if drawing { path.addLine(to: point(reach)) }
        context.stroke(path, with: .color(color.opacity(0.9)),
                       style: StrokeStyle(lineWidth: width, lineCap: .round, dash: dashed ? [cell * 0.12, cell * 0.12] : []))
        guard arrow, f >= 1 else { return }
        let tip = point(total), head = cell * 0.16
        var h = Path()
        h.move(to: CGPoint(x: tip.x - ux * head - uy * head * 0.7, y: tip.y - uy * head + ux * head * 0.7))
        h.addLine(to: tip)
        h.addLine(to: CGPoint(x: tip.x - ux * head + uy * head * 0.7, y: tip.y - uy * head - ux * head * 0.7))
        context.stroke(h, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
    }
}
