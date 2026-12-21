import SwiftUI

/// A ghost finger acting out the guide's next gesture on the board (`Game.guidedGestures`): a tap,
/// a hold, or a drag through its cells. A drag's path stays drawn as a dashed line. The finger
/// plays a few times and then rests, so it doesn't nag; a new gesture starts it again (the board
/// gives it a new identity). With Reduce Motion it stands still on the first cell.
struct GuideFinger: View {
    @Environment(\.theme) private var theme
    /// The cells the gesture goes through, in order; one cell is a tap or a hold.
    let path: [Int]
    let hold: Bool
    /// A cell's side.
    let cell: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date.now
    @State private var resting = false

    static let plays = 3.0

    var body: some View {
        ZStack(alignment: .topLeading) {
            if path.count > 1 { trail }
            if reduceMotion {
                finger(Frame(point: center(path[0]), pressed: false, opacity: 0.9))
            } else if !resting {
                TimelineView(.animation) { ctx in
                    finger(frame(at: ctx.date.timeIntervalSince(start)))
                }
            }
        }
        .frame(width: cell * 9, height: cell * 9, alignment: .topLeading)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task {
            guard !reduceMotion else { return }
            try? await Task.sleep(for: .seconds(cycle * Self.plays))
            resting = true
        }
    }

    func center(_ c: Int) -> CGPoint { CGPoint(x: (CGFloat(c % 9) + 0.5) * cell, y: (CGFloat(c / 9) + 0.5) * cell) }

    /// The drag's line through the centers of its cells.
    var trail: some View {
        Path { p in
            p.move(to: center(path[0]))
            for c in path.dropFirst() { p.addLine(to: center(c)) }
        }
        .stroke(theme.accent.opacity(0.5), style: StrokeStyle(lineWidth: max(2, cell * 0.08), lineCap: .round, lineJoin: .round,
                                                                   dash: [cell * 0.12, cell * 0.14]))
    }

    struct Frame {
        var point: CGPoint
        var pressed: Bool
        var opacity: Double
    }

    // One play: appear, press, the gesture, lift, fade, and a pause before the next.
    static let appear = 0.3, press = 0.15, tap = 0.15, holdTime = 0.9, perCell = 0.28, lift = 0.15, fade = 0.3, pause = 0.9

    /// How long the drag's line is, in cells.
    var length: Double {
        zip(path, path.dropFirst()).reduce(0) { sum, pair in
            let a = center(pair.0), b = center(pair.1)
            return sum + hypot(a.x - b.x, a.y - b.y) / cell
        }
    }

    var gestureTime: Double { path.count > 1 ? max(0.4, length * Self.perCell) : hold ? Self.holdTime : Self.tap }
    var cycle: Double { Self.appear + Self.press + gestureTime + Self.lift + Self.fade + Self.pause }

    func frame(at elapsed: Double) -> Frame {
        var t = elapsed.truncatingRemainder(dividingBy: cycle)
        let first = center(path[0])
        if t < Self.appear { return Frame(point: first, pressed: false, opacity: t / Self.appear) }
        t -= Self.appear
        if t < Self.press { return Frame(point: first, pressed: true, opacity: 1) }
        t -= Self.press
        if t < gestureTime { return Frame(point: point(at: t / gestureTime), pressed: true, opacity: 1) }
        t -= gestureTime
        let last = point(at: 1)
        if t < Self.lift { return Frame(point: last, pressed: false, opacity: 1) }
        t -= Self.lift
        if t < Self.fade { return Frame(point: last, pressed: false, opacity: 1 - t / Self.fade) }
        return Frame(point: last, pressed: false, opacity: 0)
    }

    /// The point a fraction `f` of the way along the drag (the cell itself for a tap or a hold).
    func point(at f: Double) -> CGPoint {
        guard path.count > 1 else { return center(path[0]) }
        var left = f * length * cell
        for (a, b) in zip(path, path.dropFirst()) {
            let p = center(a), q = center(b)
            let d = hypot(q.x - p.x, q.y - p.y)
            if left <= d, d > 0 { return CGPoint(x: p.x + (q.x - p.x) * left / d, y: p.y + (q.y - p.y) * left / d) }
            left -= d
        }
        return center(path.last!)
    }

    /// The finger, its tip on the point, with a ring under it while it presses.
    func finger(_ f: Frame) -> some View {
        let size = cell * 0.8
        return ZStack(alignment: .topLeading) {
            Circle()
                .fill(theme.accent.opacity(0.25))
                .frame(width: cell * 0.5, height: cell * 0.5)
                .position(f.point)
                .opacity(f.pressed ? 1 : 0)
            Image(systemName: "hand.point.up.left.fill")
                .font(.system(size: size))
                .foregroundStyle(theme.accent)
                .shadow(color: .black.opacity(0.3), radius: 3, y: 1)
                .scaleEffect(f.pressed ? 0.88 : 1, anchor: .topLeading)
                // The symbol's fingertip is near its top-left corner.
                .position(x: f.point.x + size * 0.42, y: f.point.y + size * 0.5)
        }
        .opacity(f.opacity)
    }
}
