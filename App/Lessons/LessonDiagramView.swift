import SwiftUI
import SudokuCore

/// Draws a `LessonDiagram`: the cropped part of the board, its tints, digits, notes, crosses,
/// rings and arrows, in the board's own colors.
struct LessonDiagramView: View {
    @Environment(\.theme) private var theme
    let diagram: LessonDiagram
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast

    /// The biggest a cell gets, so a single row doesn't grow huge on a wide screen.
    private let maxCell: CGFloat = 46

    var body: some View {
        let w = CGFloat(diagram.colCount) + margin, h = CGFloat(diagram.rowCount) + margin
        Canvas { ctx, size in draw(&ctx, size: size) }
            .aspectRatio(w / h, contentMode: .fit)
            .frame(maxWidth: maxCell * w, maxHeight: maxCell * h)
            .frame(maxWidth: .infinity)
            .accessibilityHidden(true)
    }

    /// Room for the row and column numbers, in cells.
    var margin: CGFloat { diagram.labels ? 0.5 : 0 }

    func draw(_ ctx: inout GraphicsContext, size: CGSize) {
        let d = diagram
        let cell = min(size.width / (CGFloat(d.colCount) + margin), size.height / (CGFloat(d.rowCount) + margin))
        let tint = CellTint(colorScheme: colorScheme, contrast: contrast)
        if d.labels {
            let font = Font.system(size: cell * 0.28, weight: .medium)
            for c in d.cols {
                ctx.draw(Text(verbatim: "\(c + 1)").font(font).foregroundStyle(.secondary),
                         at: CGPoint(x: (margin + CGFloat(c - d.cols.lowerBound) + 0.5) * cell, y: margin * cell / 2))
            }
            for r in d.rows {
                ctx.draw(Text(verbatim: "\(r + 1)").font(font).foregroundStyle(.secondary),
                         at: CGPoint(x: margin * cell / 2, y: (margin + CGFloat(r - d.rows.lowerBound) + 0.5) * cell))
            }
            ctx.translateBy(x: margin * cell, y: margin * cell)
        }
        func rect(_ c: Int) -> CGRect {
            CGRect(x: CGFloat(c % 9 - d.cols.lowerBound) * cell, y: CGFloat(c / 9 - d.rows.lowerBound) * cell, width: cell, height: cell)
        }
        func notePoint(_ c: Int, _ n: Int) -> CGPoint {
            let r = rect(c)
            return CGPoint(x: r.minX + (CGFloat((n - 1) % 3) + 0.5) * cell / 3, y: r.minY + (CGFloat((n - 1) / 3) + 0.5) * cell / 3)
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
                ctx.draw(Text(verbatim: "\(v)").font(.system(size: cell * 0.58, weight: .regular)).foregroundStyle(.primary), at: center(c))
            } else if let v = d.answers[c] {
                ctx.draw(Text(verbatim: "\(v)").font(.system(size: cell * 0.6, weight: .semibold)).foregroundStyle(.green), at: center(c))
            } else if d.questions.contains(c) {
                ctx.draw(Text(verbatim: "?").font(.system(size: cell * 0.55, weight: .semibold, design: .rounded)).foregroundStyle(theme.accent), at: center(c))
            } else if let ns = d.notes[c] {
                for n in ns {
                    let p = notePoint(c, n)
                    let mark = d.marks[c]?[n]
                    if mark == .ghost {
                        let ring = CGRect(x: p.x - cell * 0.16, y: p.y - cell * 0.16, width: cell * 0.32, height: cell * 0.32)
                        ctx.stroke(Path(ellipseIn: ring), with: .color(.yellow), style: StrokeStyle(lineWidth: 1.2, dash: [2, 2]))
                    } else if let mark, mark != .removed {
                        let disc = CGRect(x: p.x - cell * 0.16, y: p.y - cell * 0.16, width: cell * 0.32, height: cell * 0.32)
                        ctx.fill(Path(ellipseIn: disc), with: .color(color(mark).opacity(colorScheme == .dark ? 0.75 : 0.6)))
                    }
                    let text = Text(verbatim: "\(n)").font(.system(size: cell * 0.27, weight: mark == nil ? .regular : .bold))
                    switch mark {
                    case nil: ctx.draw(text.foregroundStyle(.secondary), at: p)
                    case .removed:
                        ctx.draw(text.foregroundStyle(.red), at: p)
                        var strike = Path()
                        strike.move(to: CGPoint(x: p.x - cell * 0.12, y: p.y + cell * 0.12))
                        strike.addLine(to: CGPoint(x: p.x + cell * 0.12, y: p.y - cell * 0.12))
                        ctx.stroke(strike, with: .color(.red), lineWidth: max(1, cell * 0.035))
                    case .ghost: ctx.draw(text.foregroundStyle(.secondary.opacity(0.6)), at: p)
                    default: ctx.draw(text.foregroundStyle(.primary), at: p)
                    }
                }
            }
        }

        // Chain links: solid for strong, dashed for weak, bowed a little so they miss other notes.
        // A link inside one cell (between two of its notes) is too short to read, so it isn't drawn.
        for l in d.links where l.from != l.to {
            let a = l.fromDigit.map { notePoint(l.from, $0) } ?? center(l.from)
            let b = l.toDigit.map { notePoint(l.to, $0) } ?? center(l.to)
            let dx = b.x - a.x, dy = b.y - a.y
            let len = hypot(dx, dy)
            guard len > 0 else { continue }
            let ux = dx / len, uy = dy / len
            let inset = cell * 0.17
            let start = CGPoint(x: a.x + ux * inset, y: a.y + uy * inset)
            let end = CGPoint(x: b.x - ux * inset, y: b.y - uy * inset)
            let bow = min(len * 0.12, cell * 0.6)
            // Bow toward the middle of the picture, so links along an edge stay on the board.
            let mid = CGPoint(x: (start.x + end.x) / 2, y: (start.y + end.y) / 2)
            let middle = CGPoint(x: CGFloat(d.colCount) * cell / 2, y: CGFloat(d.rowCount) * cell / 2)
            let side: CGFloat = ((middle.x - mid.x) * -uy + (middle.y - mid.y) * ux) >= 0 ? 1 : -1
            let control = CGPoint(x: mid.x - uy * bow * side, y: mid.y + ux * bow * side)
            var p = Path(); p.move(to: start); p.addQuadCurve(to: end, control: control)
            let lw = max(1.5, cell * 0.05)
            ctx.stroke(p, with: .color(.purple.opacity(0.85)),
                       style: StrokeStyle(lineWidth: lw, lineCap: .round, dash: l.strong ? [] : [lw * 2.2, lw * 2]))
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
            let color: Color = a.kind == .rulesOut ? .red.opacity(0.75) : theme.accent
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
        case .pattern: .orange
        case .fin: .purple
        case .colorC: .pink
        case .colorD: .teal
        }
    }

    func color(_ m: LessonDiagram.NoteMark) -> Color {
        switch m {
        case .key: .yellow
        case .other: .orange
        case .fin: .purple
        case .a: .blue
        case .b: .green
        case .c: .pink
        case .d: .teal
        case .removed: .red
        case .ghost: .yellow
        }
    }
}
