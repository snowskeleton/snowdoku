import SwiftUI
import SudokuCore

/// Deals a new game's givens or Fill's notes onto the board (`Deal`): each cell's springs in inside a
/// glass bubble, which pops a moment later. It draws those cells' contents itself while it runs
/// (`CellView` leaves them out), at the size and place the cells do, so nothing moves when they take over.
struct DealView: View {
    @Environment(\.theme) private var theme
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast
    let game: Game
    let deal: Deal
    let ctx: BoardContext
    let side: CGFloat
    /// Set once the board is on screen.
    @State private var start: Date?

    var body: some View {
        TimelineView(.animation(paused: start == nil)) { timeline in
            let now = start.map { timeline.date.timeIntervalSince($0) } ?? 0
            let bubbles = deal.order.indices.map { DealBubble(time: now - deal.launch($0), magnification: deal.kind == .givens ? 1.15 : 1.08) }
            ZStack(alignment: .topLeading) {
                glassLayer(bubbles)
                bursts(bubbles)
                contents(bubbles)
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

    private func centre(_ i: Int) -> CGPoint {
        let c = deal.order[i]
        return CGPoint(x: (CGFloat(c % 9) + 0.5) * cell, y: (CGFloat(c / 9) + 0.5) * cell)
    }

    /// Every bubble in one piece of glass: one effect to draw a frame, however many are up.
    @ViewBuilder private func glassLayer(_ bubbles: [DealBubble]) -> some View {
        let tint = theme.accent.opacity(CellTint(colorScheme: colorScheme, contrast: contrast).sameDigit)
        let presence = presence(bubbles)
        if ctx.glass, #available(iOS 26, macOS 26, *) {
            GlassTiles(presence: presence, tint: tint.opacity(GlassHighlights.tintShare), side: side, joins: false)
        } else {
            CellTilesShape(presence: presence, joins: false).fill(tint)
        }
    }

    private func presence(_ bubbles: [DealBubble]) -> CellPresence {
        var p = CellPresence()
        for (i, b) in bubbles.enumerated() { p.values[deal.order[i]] = b.bubble }
        return p
    }

    /// What a popped bubble leaves: its rim, spreading and thinning, and droplets flung off it.
    private func bursts(_ bubbles: [DealBubble]) -> some View {
        Canvas { ctx, _ in
            for (i, b) in bubbles.enumerated() {
                guard let t = b.pop else { continue }
                let p = centre(i), out = 1 - pow(1 - t, 3), fade = 1 - t
                let r = cell * (0.47 + 0.13 * out)
                let rim = Path(roundedRect: CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r),
                               cornerRadius: r * (0.55 + 0.45 * out), style: .continuous)
                ctx.stroke(rim, with: .color(theme.accent.opacity(0.7 * fade * fade)), lineWidth: cell * 0.07 * fade)
                // Each cell's droplets are turned by its own amount, so no two bursts look stamped.
                let turn = Double(deal.order[i]) * 2.4
                for k in 0..<8 {
                    let a = turn + Double(k) * .pi / 4
                    let reach = cell * (0.42 + (k.isMultiple(of: 2) ? 0.44 : 0.3) * out)
                    let size = cell * (k.isMultiple(of: 2) ? 0.08 : 0.055) * fade
                    ctx.fill(Path(ellipseIn: CGRect(x: p.x + cos(a) * reach - size, y: p.y + sin(a) * reach - size,
                                                    width: 2 * size, height: 2 * size)),
                             with: .color(theme.accent.opacity(0.85 * fade)))
                }
            }
        }
    }

    private func contents(_ bubbles: [DealBubble]) -> some View {
        ForEach(bubbles.indices, id: \.self) { i in
            if bubbles[i].contents > 0 {
                Group {
                    switch deal.kind {
                    case .givens:
                        Text("\(game.value(deal.order[i]))")
                            .font(CellView.digitFont(given: true, size: cell))
                    case .notes:
                        DealtNotes(game: game, cell: deal.order[i], ctx: ctx, size: cell).equatable()
                    }
                }
                .frame(width: cell, height: cell)
                .scaleEffect(bubbles[i].contents)
                .position(centre(i))
            }
        }
    }
}

/// A dealt cell's notes. They don't change while they're dealt, so they're laid out once rather
/// than every frame.
private struct DealtNotes: View, Equatable {
    let game: Game
    let cell: Int
    let ctx: BoardContext
    let size: CGFloat

    nonisolated static func == (a: Self, b: Self) -> Bool { a.cell == b.cell && a.size == b.size }

    var body: some View { NotesView(game: game, cell: cell, ctx: ctx, size: size) }
}
