import SwiftUI
import SudokuCore

/// Draws a `LessonDiagram`: the cropped part of the board, its tints, digits, notes, crosses,
/// rings and arrows, in the board's own colors.
struct LessonDiagramView: View {
    let diagram: LessonDiagram
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast

    /// The biggest a cell gets, so a single row doesn't grow huge on a wide screen.
    private let maxCell: CGFloat = 46

    var body: some View {
        let ratio = CGFloat(diagram.colCount) / CGFloat(diagram.rowCount)
        Canvas { ctx, size in draw(&ctx, size: size) }
            .aspectRatio(ratio, contentMode: .fit)
            .frame(maxWidth: maxCell * CGFloat(diagram.colCount), maxHeight: maxCell * CGFloat(diagram.rowCount))
            .frame(maxWidth: .infinity)
            .accessibilityHidden(true)
    }

    func draw(_ ctx: inout GraphicsContext, size: CGSize) {
        let d = diagram
        let cell = min(size.width / CGFloat(d.colCount), size.height / CGFloat(d.rowCount))
        let tint = CellTint(colorScheme: colorScheme, contrast: contrast)
        func rect(_ c: Int) -> CGRect {
            CGRect(x: CGFloat(c % 9 - d.cols.lowerBound) * cell, y: CGFloat(c / 9 - d.rows.lowerBound) * cell, width: cell, height: cell)
        }
        func center(_ c: Int) -> CGPoint { CGPoint(x: rect(c).midX, y: rect(c).midY) }
        let cells = d.rows.flatMap { r in d.cols.map { r * 9 + $0 } }

        // Tints.
        for c in cells {
            guard let t = d.tints[c] else { continue }
            ctx.fill(Path(rect(c)), with: .color(color(t).opacity(t == .target ? tint.hint : tint.hintHouse * 1.4)))
        }

        // Grid: thin cell lines, thick box lines, and a frame.
        var thin = Path(), thick = Path()
        let width = CGFloat(d.colCount) * cell, height = CGFloat(d.rowCount) * cell
        for i in 0...d.colCount {
            let x = CGFloat(i) * cell
            var p = Path(); p.move(to: CGPoint(x: x, y: 0)); p.addLine(to: CGPoint(x: x, y: height))
            if (d.cols.lowerBound + i) % 3 == 0 { thick.addPath(p) } else { thin.addPath(p) }
        }
        for i in 0...d.rowCount {
            let y = CGFloat(i) * cell
            var p = Path(); p.move(to: CGPoint(x: 0, y: y)); p.addLine(to: CGPoint(x: width, y: y))
            if (d.rows.lowerBound + i) % 3 == 0 { thick.addPath(p) } else { thin.addPath(p) }
        }
        ctx.stroke(thin, with: .color(.primary.opacity(0.25)), lineWidth: 0.5)
        ctx.stroke(thick, with: .color(.primary.opacity(0.85)), lineWidth: 2)
        ctx.stroke(Path(CGRect(x: 0, y: 0, width: width, height: height)), with: .color(.primary.opacity(0.85)), lineWidth: 2)

        // Crosses, under the digits and arrows.
        for c in cells where d.crossed.contains(c) {
            let r = rect(c).insetBy(dx: cell * 0.28, dy: cell * 0.28)
            var x = Path()
            x.move(to: CGPoint(x: r.minX, y: r.minY)); x.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
            x.move(to: CGPoint(x: r.maxX, y: r.minY)); x.addLine(to: CGPoint(x: r.minX, y: r.maxY))
            ctx.stroke(x, with: .color(.red.opacity(0.55)), style: StrokeStyle(lineWidth: max(1.5, cell * 0.05), lineCap: .round))
        }

        // Digits, answers, questions and notes.
        for c in cells {
            if let v = d.digits[c] {
                ctx.draw(Text("\(v)").font(.system(size: cell * 0.58, weight: .regular)).foregroundStyle(.primary), at: center(c))
            } else if let v = d.answers[c] {
                ctx.draw(Text("\(v)").font(.system(size: cell * 0.6, weight: .semibold)).foregroundStyle(.green), at: center(c))
            } else if d.questions.contains(c) {
                ctx.draw(Text("?").font(.system(size: cell * 0.55, weight: .semibold, design: .rounded)).foregroundStyle(Color.accentColor), at: center(c))
            } else if let ns = d.notes[c] {
                let r = rect(c)
                for n in ns {
                    let p = CGPoint(x: r.minX + (CGFloat((n - 1) % 3) + 0.5) * cell / 3, y: r.minY + (CGFloat((n - 1) / 3) + 0.5) * cell / 3)
                    ctx.draw(Text("\(n)").font(.system(size: cell * 0.27)).foregroundStyle(.secondary), at: p)
                }
            }
        }

        // Rings around the digits doing the work.
        for c in cells where d.rings.contains(c) {
            let r = rect(c).insetBy(dx: cell * 0.12, dy: cell * 0.12)
            ctx.stroke(Path(ellipseIn: r), with: .color(.orange), lineWidth: max(2, cell * 0.06))
        }

        // Arrows: from just outside the source's ring to the middle of the target's edge.
        for a in d.arrows {
            let from = center(a.from), to = center(a.to)
            let dx = to.x - from.x, dy = to.y - from.y
            let len = hypot(dx, dy)
            guard len > 0 else { continue }
            let ux = dx / len, uy = dy / len
            let start = CGPoint(x: from.x + ux * cell * 0.42, y: from.y + uy * cell * 0.42)
            let end = CGPoint(x: to.x - ux * cell * 0.4, y: to.y - uy * cell * 0.4)
            let color: Color = a.kind == .rulesOut ? .red.opacity(0.75) : .accentColor
            let lw = max(1.5, cell * 0.055)
            var line = Path(); line.move(to: start); line.addLine(to: end)
            ctx.stroke(line, with: .color(color), style: StrokeStyle(lineWidth: lw, lineCap: .round))
            let head = cell * 0.2
            var tip = Path()
            tip.move(to: CGPoint(x: end.x + ux * head * 0.4, y: end.y + uy * head * 0.4))
            tip.addLine(to: CGPoint(x: end.x - ux * head + uy * head * 0.55, y: end.y - uy * head - ux * head * 0.55))
            tip.addLine(to: CGPoint(x: end.x - ux * head - uy * head * 0.55, y: end.y - uy * head + ux * head * 0.55))
            tip.closeSubpath()
            ctx.fill(tip, with: .color(color))
        }
    }

    func color(_ t: LessonDiagram.Tint) -> Color {
        switch t {
        case .house: .yellow
        case .house2: .blue
        case .house3: .green
        case .ruledOut: .gray
        case .target: .green
        }
    }
}
