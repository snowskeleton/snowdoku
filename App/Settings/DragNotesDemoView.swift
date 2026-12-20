import SwiftUI

/// Settings → Entry → Drag to add notes: a looping picture of a drag. The 4 is armed on the notes
/// pad; a fingertip presses on one cell, slides along the row, and each empty cell it crosses gets
/// a 4 note (the given it passes over doesn't). Drawn like `SmartEntryDemoView`, from the time alone.
struct DragNotesDemoView: View {
    @Environment(\.theme) private var theme
    @State private var start = Date.now
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static let digits = [0: 7, 3: 2, 6: 9, 8: 1]
    static let notes = [1: [3, 6], 2: [5], 4: [1, 8], 5: [3], 7: [5, 8]]
    static let armed = 4
    /// The drag: from the first cell's middle to the last's, between these times.
    static let fromCell = 1, toCell = 5
    static let pressTime = 1.0, dragStart = 1.15, dragEnd = 3.15, liftTime = 3.35
    static let loop = 5.8

    /// The fingertip's column (in cells) at `t` while it's on the row.
    static func dragX(at t: Double, smooth: Bool) -> Double {
        let u = min(max((t - dragStart) / (dragEnd - dragStart), 0), 1)
        let e = smooth ? u * u * (3 - 2 * u) : u
        return Double(fromCell) + 0.5 + e * Double(toCell - fromCell)
    }

    /// When the drag reaches `cell` and notes the armed digit there, if it does.
    static func noteTime(_ cell: Int, smooth: Bool) -> Double? {
        guard (fromCell...toCell).contains(cell), digits[cell] == nil else { return nil }
        if cell == fromCell { return pressTime }
        // The first time the fingertip's x passes the cell's middle.
        var t = dragStart
        while t < dragEnd, dragX(at: t, smooth: smooth) < Double(cell) + 0.5 { t += 0.01 }
        return t
    }

    var body: some View {
        TimelineView(.animation) { timeline in
            let t = max(0, timeline.date.timeIntervalSince(start)).truncatingRemainder(dividingBy: Self.loop)
            Canvas { ctx, size in draw(&ctx, size: size, t: t) }
        }
        .aspectRatio(SmartEntryDemo.width / SmartEntryDemo.height, contentMode: .fit)
        .frame(maxWidth: 46 * SmartEntryDemo.width)
        .frame(maxWidth: .infinity)
        .onAppear { start = .now }
        .accessibilityElement()
        .accessibilityLabel("With 4 chosen on the notes pad, a finger drags along the row. Each empty cell it crosses gets a 4 note.")
    }

    func draw(_ ctx: inout GraphicsContext, size: CGSize, t: Double) {
        let cell = min(size.width / SmartEntryDemo.width, size.height / SmartEntryDemo.height)
        let tint = CellTint(colorScheme: colorScheme, contrast: contrast)
        let smooth = !reduceMotion
        ctx.opacity = min(1, t / 0.3, (Self.loop - t) / 0.5)

        func rect(_ c: Int) -> CGRect { CGRect(x: Double(c) * cell, y: 0, width: cell, height: cell) }
        func notePoint(_ c: Int, _ n: Int) -> CGPoint {
            CGPoint(x: (Double(c) + (Double((n - 1) % 3) + 0.5) / 3) * cell, y: (Double((n - 1) / 3) + 0.5) / 3 * cell)
        }

        // The cells the drag has noted so far, tinted like notes of the highlighted digit.
        for c in 0..<9 {
            if let at = Self.noteTime(c, smooth: smooth), t >= at {
                ctx.fill(Path(rect(c)), with: .color(theme.accent.opacity(tint.noteDigit)))
            }
        }

        // The drag's trail, under the grid lines, while the finger is down.
        if t >= Self.pressTime {
            let x = Self.dragX(at: min(t, Self.liftTime), smooth: smooth)
            let fade = t < Self.liftTime ? 1 : max(0, 1 - (t - Self.liftTime) / 0.5)
            var trail = Path()
            trail.move(to: CGPoint(x: (Double(Self.fromCell) + 0.5) * cell, y: 0.5 * cell))
            trail.addLine(to: CGPoint(x: x * cell, y: 0.5 * cell))
            ctx.stroke(trail, with: .color(theme.accent.opacity(0.35 * fade)),
                       style: StrokeStyle(lineWidth: cell * 0.22, lineCap: .round))
        }

        // Grid.
        var thin = Path(), thick = Path()
        for i in 0...9 {
            var p = Path()
            p.move(to: CGPoint(x: Double(i) * cell, y: 0)); p.addLine(to: CGPoint(x: Double(i) * cell, y: cell))
            if i % 3 == 0 { thick.addPath(p) } else { thin.addPath(p) }
        }
        ctx.stroke(thin, with: .color(.primary.opacity(0.25)), lineWidth: 0.5)
        ctx.stroke(thick, with: .color(.primary.opacity(0.85)), lineWidth: 2)
        ctx.stroke(Path(CGRect(x: 0, y: 0, width: 9 * cell, height: cell)), with: .color(.primary.opacity(0.85)), lineWidth: 2)

        // Givens, the notes already there, and the armed digit's notes popping in.
        for c in 0..<9 {
            if let v = Self.digits[c] {
                ctx.draw(Text("\(v)").font(.system(size: cell * 0.62, weight: .semibold, design: .rounded)).foregroundStyle(.primary),
                         at: CGPoint(x: rect(c).midX, y: rect(c).midY))
                continue
            }
            for n in Self.notes[c] ?? [] {
                ctx.draw(Text("\(n)").font(.system(size: cell * 0.27)).foregroundStyle(.secondary), at: notePoint(c, n))
            }
            if let at = Self.noteTime(c, smooth: smooth), t >= at {
                let u = min(1, (t - at) / 0.2)
                var layer = ctx
                layer.opacity *= u
                layer.draw(Text("\(Self.armed)").font(.system(size: cell * 0.27 * (0.4 + 0.6 * backOut(u)), weight: .bold))
                    .foregroundStyle(theme.accent), at: notePoint(c, Self.armed))
            }
        }

        // The notes pad, with the 4 armed.
        ctx.draw(Text("Notes pad").font(.system(size: cell * 0.26, weight: .medium)).foregroundStyle(.secondary),
                 at: CGPoint(x: 0.05 * cell, y: (SmartEntryDemo.padTop - 0.2) * cell), anchor: .leading)
        for d in 1...9 {
            let key = CGRect(x: (Double(d - 1) + 0.06) * cell, y: SmartEntryDemo.padTop * cell,
                             width: cell * 0.88, height: SmartEntryDemo.keyHeight * cell)
            let armed = d == Self.armed
            ctx.fill(Path(roundedRect: key, cornerRadius: cell * 0.16), with: .color(armed ? theme.accent : .primary.opacity(0.08)))
            let p = CGPoint(x: key.minX + (Double((d - 1) % 3) + 0.5) / 3 * key.width,
                            y: key.minY + (Double((d - 1) / 3) + 0.5) / 3 * key.height)
            let label = Text("\(d)").font(.system(size: cell * 0.3, weight: .semibold))
            ctx.draw(armed ? label.foregroundStyle(.white) : label.foregroundStyle(.primary), at: p)
        }

        // The fingertip: drifts in, presses, slides, lifts and drifts away.
        let rest = CGPoint(x: 0.8, y: 0.9)
        let startPoint = CGPoint(x: Double(Self.fromCell) + 0.5, y: 0.5)
        var point: CGPoint, opacity = 1.0
        func ease(_ x: Double) -> Double { let x = min(max(x, 0), 1); return smooth ? x * x * (3 - 2 * x) : (x < 0.5 ? 0 : 1) }
        if t < Self.pressTime {
            let u = ease((t - 0.3) / (Self.pressTime - 0.15 - 0.3))
            point = CGPoint(x: startPoint.x + rest.x * (1 - u), y: startPoint.y + rest.y * (1 - u))
            opacity = min(max((t - 0.15) / 0.3, 0), 1)
        } else if t < Self.liftTime {
            point = CGPoint(x: Self.dragX(at: t, smooth: smooth), y: 0.5)
        } else {
            let u = ease((t - Self.liftTime - 0.1) / 0.6)
            let end = CGPoint(x: Double(Self.toCell) + 0.5, y: 0.5)
            point = CGPoint(x: end.x + rest.x * u, y: end.y + rest.y * u)
            opacity = 1 - u
        }
        guard opacity > 0 else { return }
        let press = t < Self.pressTime ? max(0, 1 + (t - Self.pressTime) / 0.1)
            : t < Self.liftTime ? 1 : max(0, 1 - (t - Self.liftTime) / 0.18)
        let r = cell * 0.34 * (1 - 0.14 * press)
        let lift = cell * 0.08 * (1 - press)
        let disc = CGRect(x: point.x * cell - r, y: point.y * cell - r - lift, width: 2 * r, height: 2 * r)
        ctx.drawLayer { layer in
            layer.opacity = opacity
            layer.addFilter(.shadow(color: .black.opacity(0.3 * (1 - press) + 0.1), radius: cell * (0.06 + 0.1 * (1 - press)), y: lift))
            layer.fill(Path(ellipseIn: disc), with: .color(Color(white: colorScheme == .dark ? 0.85 : 0.5).opacity(0.22 + 0.18 * press)))
            layer.stroke(Path(ellipseIn: disc), with: .color(.white.opacity(0.9)), lineWidth: max(1.5, cell * 0.04))
        }
    }

    /// Overshoots a little and settles, for a note popping in.
    func backOut(_ u: Double) -> Double {
        let s = 1.7, x = u - 1
        return 1 + (s + 1) * x * x * x + s * x * x
    }
}
