import SwiftUI
import SudokuCore

/// Deals a new game's givens or Fill's candidates onto the board (`Deal`): each springs in inside a
/// glass bubble, which pops a moment later. It draws those numbers itself while it runs (the cells
/// leave them out), at the size and place the cells do, so nothing moves when they take over.
struct DealView: View {
    @Environment(\.theme) private var theme
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast
    let game: Game
    let deal: Deal
    let glass: Bool
    let side: CGFloat
    /// Where the cells lay out the candidates, and how they look there.
    let notes: [Candidate: DealtNote]
    /// Set once the board is on screen.
    @State private var start: Date?

    var body: some View {
        GeometryReader { geo in
            let spots = deal.order.map { spot($0, geo) }
            TimelineView(.animation(paused: start == nil)) { timeline in
                let now = start.map { timeline.date.timeIntervalSince($0) } ?? 0
                let bubbles = deal.order.indices.map { DealBubble(time: now - deal.launch($0)) }
                // Every bubble in one piece of glass: one effect to draw a frame, however many are up.
                let path = path(bubbles, spots)
                ZStack(alignment: .topLeading) {
                    glassLayer(path)
                    // All the rest in one layer too.
                    ZStack(alignment: .topLeading) {
                        if glass, GlassHighlights.isAvailable { GlassLight(path: path, weight: weight) }
                        Canvas { ctx, _ in
                            for (i, b) in bubbles.enumerated() {
                                if let t = b.pop { burst(t, at: spots[i], turn: Double(i) * 2.4, in: ctx) }
                            }
                            for (i, b) in bubbles.enumerated() where b.contents > 0 {
                                var ctx = ctx
                                ctx.translateBy(x: spots[i].centre.x, y: spots[i].centre.y)
                                ctx.scaleBy(x: b.contents, y: b.contents)
                                ctx.draw(spots[i].text, at: .zero)
                            }
                        }
                    }
                    .drawingGroup()
                }
            }
        }
        .frame(width: side, height: side)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task {
            game.hold(.dealing)
            start = .now
            // Cut short when the board goes away: the numbers are then simply there when it's back.
            try? await Task.sleep(for: .seconds(deal.duration))
            // Another deal may have taken over meanwhile.
            if game.deal?.id == deal.id { game.finishDeal() }
        }
    }

    private var cell: CGFloat { side / 9 }
    /// The room a number has: its cell, or a note's share of it.
    private var room: CGFloat { deal.kind == .givens ? cell : cell * 0.285 }

    /// A number's place on the board.
    private struct Spot {
        let centre: CGPoint
        let text: Text
    }

    private func spot(_ n: Candidate, _ geo: GeometryProxy) -> Spot {
        if let note = notes[n] {
            return Spot(centre: geo[note.centre], text: Text("\(n.digit)").font(note.font).foregroundStyle(note.style))
        }
        return Spot(centre: CGPoint(x: (CGFloat(n.cell % 9) + 0.5) * cell, y: (CGFloat(n.cell / 9) + 0.5) * cell),
                    text: Text(deal.kind == .givens ? "\(n.digit)" : "").font(CellView.digitFont(given: true, size: cell)))
    }

    /// The bubbles' rim and shadow, next to a cell-sized bubble's.
    private var weight: CGFloat { deal.kind == .givens ? 1 : 0.45 }

    @ViewBuilder private func glassLayer(_ path: Path) -> some View {
        let tint = theme.accent.opacity(CellTint(colorScheme: colorScheme, contrast: contrast).sameDigit)
        if glass, #available(iOS 26, macOS 26, *) {
            if !path.isEmpty { GlassPiece(path: path, tint: tint.opacity(GlassHighlights.tintShare), weight: weight) }
        } else {
            path.fill(tint)
        }
    }

    private func path(_ bubbles: [DealBubble], _ spots: [Spot]) -> Path {
        var path = Path()
        for (i, b) in bubbles.enumerated() {
            // A given's bubble stands clear of the grid lines, as the highlight's glass does.
            let width = room * b.bubble - (deal.kind == .givens ? 3 : 0)
            guard width > 0 else { continue }
            path.addRoundedRect(in: CGRect(x: spots[i].centre.x - width / 2, y: spots[i].centre.y - width / 2, width: width, height: width),
                                cornerSize: CGSize(width: width * 0.28, height: width * 0.28), style: .continuous)
        }
        return path
    }

    /// What a popped bubble leaves, `t` of the way through: its rim, spreading and thinning, and
    /// droplets flung off it. Each is turned by its own amount, so no two look stamped.
    private func burst(_ t: Double, at spot: Spot, turn: Double, in ctx: GraphicsContext) {
        let p = spot.centre, out = 1 - pow(1 - t, 3), fade = 1 - t
        let r = room * (0.47 + 0.13 * out)
        let rim = Path(roundedRect: CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r),
                       cornerRadius: r * (0.55 + 0.45 * out), style: .continuous)
        ctx.stroke(rim, with: .color(theme.accent.opacity(0.7 * fade * fade)), lineWidth: room * 0.07 * fade)
        for k in 0..<8 {
            let a = turn + Double(k) * .pi / 4
            let reach = room * (0.42 + (k.isMultiple(of: 2) ? 0.44 : 0.3) * out)
            let size = room * (k.isMultiple(of: 2) ? 0.08 : 0.055) * fade
            ctx.fill(Path(ellipseIn: CGRect(x: p.x + cos(a) * reach - size, y: p.y + sin(a) * reach - size,
                                            width: 2 * size, height: 2 * size)),
                     with: .color(theme.accent.opacity(0.85 * fade)))
        }
    }
}

/// How a cell draws a candidate being dealt, reported by `NotesView` for `DealView` to draw it the same.
struct DealtNote {
    let centre: Anchor<CGPoint>
    let font: Font
    let style: AnyShapeStyle

    struct Key: PreferenceKey {
        static var defaultValue: [Candidate: DealtNote] { [:] }
        static func reduce(value: inout [Candidate: DealtNote], nextValue: () -> [Candidate: DealtNote]) {
            value.merge(nextValue()) { a, _ in a }
        }
    }
}
