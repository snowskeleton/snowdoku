import SwiftUI

/// Plays a `SmartEntryDemo` on a loop: the row and pad in the board's own colors, a fingertip that
/// glides and taps (with a ripple), notes that pop away, and the last note growing into a digit.
/// Every frame is worked out from the time alone, so there's no state to drift.
struct SmartEntryDemoView: View {
    @Environment(\.theme) private var theme
    let demo: SmartEntryDemo
    @State private var start = Date.now
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation) { timeline in
            let t = max(0, timeline.date.timeIntervalSince(start)).truncatingRemainder(dividingBy: demo.loop)
            Canvas { ctx, size in draw(&ctx, size: size, t: t) }
        }
        .aspectRatio(SmartEntryDemo.width / SmartEntryDemo.height, contentMode: .fit)
        .frame(maxWidth: 46 * SmartEntryDemo.width)
        .frame(maxWidth: .infinity)
        .onAppear { start = .now }
        .accessibilityElement()
        .accessibilityLabel(demo.accessibilityLabel)
    }

    func draw(_ ctx: inout GraphicsContext, size: CGSize, t: Double) {
        let cell = min(size.width / SmartEntryDemo.width, size.height / SmartEntryDemo.height)
        let tint = CellTint(colorScheme: colorScheme, contrast: contrast)
        let entry = demo.entry
        let entered = t >= demo.entryTime
        // Fade in at the start of each loop and out at its end.
        ctx.opacity = min(1, t / 0.3, (demo.loop - t) / 0.5)

        func rect(_ c: Int) -> CGRect { CGRect(x: Double(c) * cell, y: 0, width: cell, height: cell) }
        func notePoint(_ c: Int, _ n: Int) -> CGPoint {
            CGPoint(x: (Double(c) + (Double((n - 1) % 3) + 0.5) / 3) * cell, y: (Double((n - 1) / 3) + 0.5) / 3 * cell)
        }
        func hasNote(_ c: Int, _ d: Int) -> Bool {
            demo.allNotes(c).contains(d) && (demo.addition(of: d, in: c).map { t >= $0 } ?? true)
                && (demo.removal(of: d, in: c).map { t < $0 } ?? true)
        }

        // Cell tints: the armed digit's notes, the selected cell and its row.
        for c in 0..<9 {
            var fill: Color?
            if c == demo.selected {
                fill = theme.accent.opacity(tint.selected)
            } else if let a = demo.armed {
                if entered && c == entry.cell { fill = theme.accent.opacity(tint.sameDigit) }
                else if demo.digits[c] == nil && hasNote(c, a) { fill = theme.accent.opacity(tint.noteDigit) }
            } else if demo.selected != nil {
                fill = theme.accent.opacity(tint.peer)
            }
            if let fill { ctx.fill(Path(rect(c)), with: .color(fill)) }
        }
        // The new digit's flash, like the board's: snaps on and fades.
        if entered {
            let glow = max(0, 1 - (t - demo.entryTime) / 1.2)
            ctx.fill(Path(rect(entry.cell)), with: .color(theme.accent.opacity(0.5 * glow)))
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
        if let s = demo.selected {
            ctx.stroke(Path(rect(s).insetBy(dx: cell * 0.025, dy: cell * 0.025)), with: .color(theme.accent), lineWidth: max(2, cell * 0.05))
        }

        // Givens and notes. A removed note swells and fades.
        for c in 0..<9 {
            if let v = demo.digits[c] {
                ctx.draw(Text("\(v)").font(.system(size: cell * 0.62, weight: .semibold, design: .rounded)).foregroundStyle(.primary),
                         at: CGPoint(x: rect(c).midX, y: rect(c).midY))
                continue
            }
            for n in demo.allNotes(c) {
                if c == entry.cell && n == entry.digit && entered { continue }
                var alpha = 1.0, scale = 1.0
                // An added note pops in.
                if let added = demo.addition(of: n, in: c) {
                    guard t >= added else { continue }
                    let u = min(1, (t - added) / 0.2)
                    alpha = u; scale = 0.4 + 0.6 * backOut(u)
                }
                if let gone = demo.removal(of: n, in: c), t >= gone {
                    let u = (t - gone) / 0.3
                    guard u < 1 else { continue }
                    alpha = 1 - u; scale = 1 + 0.8 * u
                }
                let bold = n == demo.armed
                let text = Text("\(n)").font(.system(size: cell * 0.27 * scale, weight: bold ? .bold : .regular))
                var layer = ctx
                layer.opacity *= alpha
                layer.draw(bold ? text.foregroundStyle(theme.accent) : text.foregroundStyle(.secondary), at: notePoint(c, n))
            }
        }

        // The entered digit grows out of its note into the middle of the cell.
        if entered {
            let u = min(1, (t - demo.entryTime) / 0.45)
            let move = 1 - pow(1 - u, 3)
            let grow = backOut(u)
            let from = notePoint(entry.cell, entry.digit), to = CGPoint(x: rect(entry.cell).midX, y: rect(entry.cell).midY)
            let size = cell * (0.27 + (0.62 - 0.27) * grow)
            ctx.draw(Text("\(entry.digit)").font(.system(size: max(1, size), weight: .regular, design: .rounded)).foregroundStyle(theme.accent),
                     at: CGPoint(x: from.x + (to.x - from.x) * move, y: from.y + (to.y - from.y) * move))
        }

        // The notes pad.
        ctx.draw(Text("Notes pad").font(.system(size: cell * 0.26, weight: .medium)).foregroundStyle(.secondary),
                 at: CGPoint(x: 0.05 * cell, y: (SmartEntryDemo.padTop - 0.2) * cell), anchor: .leading)
        for d in 1...9 {
            let key = CGRect(x: (Double(d - 1) + 0.06) * cell, y: SmartEntryDemo.padTop * cell,
                             width: cell * 0.88, height: SmartEntryDemo.keyHeight * cell)
            let shape = Path(roundedRect: key, cornerRadius: cell * 0.16)
            let pressed = demo.taps.map { tap -> Double in
                guard tap.onKey && tap.digit == d else { return 0 }
                let x = t - tap.time
                return x < -0.05 ? 0 : max(0, 1 - max(0, x) / 0.35)
            }.max() ?? 0
            let armed = d == demo.armed
            ctx.fill(shape, with: .color(armed ? theme.accent : .primary.opacity(0.08 + 0.18 * pressed)))
            // Small digits in their notes positions, as on the real notes pad.
            let p = CGPoint(x: key.minX + (Double((d - 1) % 3) + 0.5) / 3 * key.width,
                            y: key.minY + (Double((d - 1) / 3) + 0.5) / 3 * key.height)
            let label = Text("\(d)").font(.system(size: cell * 0.3, weight: .semibold))
            ctx.draw(armed ? label.foregroundStyle(.white) : label.foregroundStyle(.primary), at: p)
        }

        // A hold: a ring fills around the fingertip until the digit goes in.
        for tap in demo.taps where tap.hold && t >= tap.time && t < tap.time + SmartEntryDemo.holdTime {
            let p = demo.point(tap), u = (t - tap.time) / SmartEntryDemo.holdTime
            var arc = Path()
            arc.addArc(center: CGPoint(x: p.x * cell, y: p.y * cell), radius: cell * 0.46,
                       startAngle: .degrees(-90), endAngle: .degrees(-90 + 360 * u), clockwise: false)
            ctx.stroke(arc, with: .color(theme.accent), style: StrokeStyle(lineWidth: max(2, cell * 0.07), lineCap: .round))
        }

        // Ripples where the finger lands (a hold's, when its digit goes in).
        if !reduceMotion {
            for tap in demo.taps {
                let x = t - tap.time - (tap.hold ? SmartEntryDemo.holdTime : 0)
                guard x >= 0 && x < 0.55 else { continue }
                let p = demo.point(tap), u = x / 0.55
                let r = cell * (0.3 + 0.45 * u)
                ctx.stroke(Path(ellipseIn: CGRect(x: p.x * cell - r, y: p.y * cell - r, width: 2 * r, height: 2 * r)),
                           with: .color(theme.accent.opacity(0.7 * (1 - u))), lineWidth: max(1.5, cell * 0.05))
            }
        }

        // The fingertip: a soft disc that lifts (shadow) between taps and sinks in on a tap.
        let f = demo.finger(at: t, smooth: !reduceMotion)
        guard f.opacity > 0 else { return }
        let r = cell * 0.34 * (1 - 0.14 * f.press)
        let lift = cell * 0.08 * (1 - f.press)
        let disc = CGRect(x: f.point.x * cell - r, y: f.point.y * cell - r - lift, width: 2 * r, height: 2 * r)
        ctx.drawLayer { layer in
            layer.opacity = f.opacity
            layer.addFilter(.shadow(color: .black.opacity(0.3 * (1 - f.press) + 0.1), radius: cell * (0.06 + 0.1 * (1 - f.press)), y: lift))
            layer.fill(Path(ellipseIn: disc), with: .color(Color(white: colorScheme == .dark ? 0.85 : 0.5).opacity(0.22 + 0.18 * f.press)))
            layer.stroke(Path(ellipseIn: disc), with: .color(.white.opacity(0.9)), lineWidth: max(1.5, cell * 0.04))
        }
    }

    /// Overshoots a little and settles, for the digit popping in.
    func backOut(_ u: Double) -> Double {
        let s = 1.7, x = u - 1
        return 1 + (s + 1) * x * x * x + s * x * x
    }
}
