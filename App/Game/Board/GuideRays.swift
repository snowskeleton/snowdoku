import SwiftUI
import SudokuCore

/// Guided mode's reasons, drawn over the board (`GuideMove.rays`): each cause gets its own color, a
/// ring, and a line along its row or column that crosses off, with an X, the cells it rules out.
/// The lines draw out one after another, then stay until the move is made.
struct GuideRays: View {
    let rays: [GuideRay]
    /// Per cell, whether it holds a digit: the lines pass under them.
    let filled: [Bool]
    /// Per cell, whether it has notes: those get a small X where the digit's note would be.
    let noted: [Bool]
    /// The cells the move is about: a line ends at their edge, with no X, clear of what the move writes there.
    let targets: Set<Int>
    /// One cell's side.
    let cell: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var progress = 0.0

    var body: some View {
        RaysCanvas(rays: rays, filled: filled, noted: noted, targets: targets, cell: cell, progress: progress)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .onAppear {
                let end = RaysCanvas.end(rays.count)
                if reduceMotion {
                    progress = end
                } else {
                    // Many lines (a pair's dozen) draw faster, to take no longer than a naked single's eight.
                    withAnimation(.linear(duration: min(end, RaysCanvas.end(8)) * 0.45).delay(0.15)) { progress = end }
                }
            }
    }

    /// The colors, one per cause in turn. Green, blue and red already mean the move, the
    /// selection and removals.
    nonisolated static let palette: [Color] = [.orange, .purple, .teal, .pink, .indigo, .brown]

    /// Each ray's color, from `palette` in turn; gray (nil) for the player's own eliminations.
    nonisolated static func colors(_ rays: [GuideRay]) -> [Color?] {
        var i = 0
        return rays.map { ray in
            guard !ray.from.isEmpty else { return nil }
            defer { i += 1 }
            return palette[i % palette.count]
        }
    }

    /// The notes a ray starts from (a pattern's), drawn by `NotesView` in the ray's color, or both rays' for one
    /// that's in two patterns.
    nonisolated static func sourceNotes(_ rays: [GuideRay]) -> [Candidate: [Color]] {
        var out: [Candidate: [Color]] = [:]
        for (ray, color) in zip(rays, colors(rays)) {
            guard let color else { continue }
            for x in ray.notes { out[x, default: []].append(color) }
        }
        return out
    }
}

/// The drawing, at `progress`: ray `i` draws over `i * stagger ..< i * stagger + 1`.
private struct RaysCanvas: View, Animatable {
    let rays: [GuideRay]
    let filled: [Bool]
    let noted: [Bool]
    let targets: Set<Int>
    let cell: CGFloat
    var progress: Double

    nonisolated var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    static let stagger = 0.6
    static func end(_ count: Int) -> Double { Double(max(count - 1, 0)) * stagger + 1 }

    var body: some View {
        Canvas { context, _ in
            for (i, (ray, color)) in zip(rays, GuideRays.colors(rays)).enumerated() {
                let f = min(max(progress - Double(i) * Self.stagger, 0), 1)
                draw(ray, f: f, color: color ?? .gray, in: &context)
            }
        }
    }

    var width: CGFloat { max(2, cell * 0.07) }

    /// Whether lines stay clear of the cell's middle: it has notes, or the move writes there.
    func written(_ c: Int) -> Bool { noted[c] || targets.contains(c) }

    func center(_ c: Int) -> CGPoint {
        CGPoint(x: (CGFloat(c % 9) + 0.5) * cell, y: (CGFloat(c / 9) + 0.5) * cell)
    }

    func draw(_ ray: GuideRay, f: Double, color: Color, in context: inout GraphicsContext) {
        guard f > 0 else { return }
        // The cause: a ring round the placed digit. Noted causes are colored by `NotesView`,
        // which knows where each note sits.
        for c in ray.from where filled[c] {
            let ring = Path(ellipseIn: CGRect(origin: center(c), size: .zero).insetBy(dx: -cell * 0.4, dy: -cell * 0.4))
            context.stroke(ring, with: .color(color.opacity(min(f * 3, 1))), style: StrokeStyle(lineWidth: width * 0.8))
        }
        // How far each cross has come in: with the line that reaches it, else (seen through the box, the
        // player's own, or in a cell of the pattern itself) with the ray.
        var crosses = Dictionary(uniqueKeysWithValues: ray.crossed.map { ($0, f) })
        for (start, far) in lines(ray) {
            let step = (far < start ? -1 : 1) * (far / 9 == start / 9 ? 1 : 9)
            let a = center(start), b = center(far)
            let length = hypot(b.x - a.x, b.y - a.y)
            let ux = (b.x - a.x) / length, uy = (b.y - a.y) / length
            // Start at the ring's (or the cell's) edge; reach the far cell's centre, or its edge
            // over notes, at f = 1.
            let inset = cell * 0.4
            let from = CGPoint(x: a.x + ux * inset, y: a.y + uy * inset)
            let total = length - inset - (written(far) ? cell * 0.4 : 0)
            let reach = total * f
            // Gaps over the digits and notes the line passes, so they stay readable.
            var gaps: [ClosedRange<CGFloat>] = []
            for (i, c) in stride(from: start, through: far, by: step).enumerated().dropFirst() {
                let mid = CGFloat(i) * cell - inset
                if c != far, filled[c] || written(c) { gaps.append((mid - cell * 0.36)...(mid + cell * 0.36)) }
                // Its cross appears as the line reaches its edge.
                if crosses[c] != nil { crosses[c] = (reach - mid + cell * 0.5) / (cell * 0.25) + 1 }
            }
            var path = Path()
            var t: CGFloat = 0
            for g in gaps + [(total + 1)...(total + 1)] {
                let stop = min(g.lowerBound, reach)
                if stop > t {
                    path.move(to: CGPoint(x: from.x + ux * t, y: from.y + uy * t))
                    path.addLine(to: CGPoint(x: from.x + ux * stop, y: from.y + uy * stop))
                }
                t = max(t, g.upperBound)
                if t >= reach { break }
            }
            context.stroke(path, with: .color(color.opacity(0.85)), style: StrokeStyle(lineWidth: width, lineCap: .round))
        }
        for (c, alpha) in crosses where !targets.contains(c) { cross(c, alpha: alpha, color: color, in: &context) }
    }

    /// The lines a ray needs: each way out from its cause to the farthest cell it rules out there. Cells between
    /// two of the cause's get one from each side, to meet at the last of them.
    func lines(_ ray: GuideRay) -> [(start: Int, far: Int)] {
        // Along a row or a column, cell numbers only go up.
        let on = ray.from.sorted(), out = ray.crossed.filter { !on.contains($0) }.sorted()
        guard ray.line != nil, let first = out.first, let last = out.last else { return [] }
        var lines: [(start: Int, far: Int)] = []
        if first < on[0] { lines.append((on[0], first)) }
        if last > on[on.count - 1] { lines.append((on[on.count - 1], last)) }
        for (a, b) in zip(on, on.dropFirst()) {
            if let far = out.last(where: { a < $0 && $0 < b }) { lines += [(a, far), (b, far)] }
        }
        return lines
    }

    func cross(_ c: Int, alpha: Double, color: Color, in context: inout GraphicsContext) {
        let a = min(max(alpha, 0), 1)
        guard a > 0 else { return }
        // Over notes, bigger but faint and thin, so the notes stay readable.
        let faint = noted[c]
        let p = center(c), d = cell * (faint ? 0.28 : 0.2)
        var x = Path()
        x.move(to: CGPoint(x: p.x - d, y: p.y - d)); x.addLine(to: CGPoint(x: p.x + d, y: p.y + d))
        x.move(to: CGPoint(x: p.x + d, y: p.y - d)); x.addLine(to: CGPoint(x: p.x - d, y: p.y + d))
        context.stroke(x, with: .color(color.opacity(faint ? a * 0.45 : a)),
                       style: StrokeStyle(lineWidth: faint ? width * 0.7 : width, lineCap: .round))
    }
}
