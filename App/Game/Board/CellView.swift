import SwiftUI
import SudokuCore

/// One cell. It draws what its `CellContext` says and reads nothing else off the game, so it's drawn
/// again only when that changes (`==`).
struct CellView: View, Equatable {
    @Environment(\.theme) private var theme
    let game: Game
    let cell: Int
    let ctx: CellContext
    let size: CGFloat
    /// A drag is under the finger. It only sets how fast the next change springs, so it's no reason to draw again.
    let isStroking: Bool
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    nonisolated static func == (a: CellView, b: CellView) -> Bool {
        a.game === b.game && a.cell == b.cell && a.size == b.size && a.ctx == b.ctx
    }

    var body: some View {
        let v = ctx.value
        ZStack {
            Rectangle().fill(background)
            // The selected cell gets an outline too, so it stands out from same-digit tints.
            if ctx.isSelected {
                Rectangle()
                    .strokeBorder(theme.accent, lineWidth: max(2, size * 0.05))
                    .allowsHitTesting(false)
            }
            // A flash (a completed digit, an auto-completed cell) snaps on and fades slowly.
            Rectangle()
                .fill(theme.accent)
                .keyframeAnimator(initialValue: 0.0, trigger: ctx.flashes) { content, glow in
                    content.opacity(glow)
                } keyframes: { _ in
                    LinearKeyframe(0.45, duration: 0.08)
                    CubicKeyframe(0.45, duration: 0.15)
                    CubicKeyframe(0, duration: 1.1)
                }
                .allowsHitTesting(false)
            // Under glass, the cell's contents are magnified a little, as through a lens.
            Group {
            if v != 0 {
                Text("\(v)")
                    .font(Self.digitFont(given: ctx.isGiven, size: size))
                    .foregroundStyle(valueColor)
                    // Outside a spotlight digits stay readable (they're the clues) but step back,
                    // except the highlighted digit, which is what the player scans for.
                    // While it's dealt, `DealView` draws it.
                    .opacity(ctx.isDealt ? 0 : ctx.isDimmed ? 0.55 : 1)
            } else {
                NotesView(cell: cell, ctx: ctx.notes, size: size).equatable()
            }
            }
            // Only the size springs; the contents (a note turning bold, its color) change at once,
            // so they never trail the lens.
            .transaction { $0.animation = nil }
            .scaleEffect(magnification)
            // With Reduce Motion the lens doesn't spring: the size just changes. Under a drag it springs
            // quickly, keeping up with the glass.
            .animation(reduceMotion ? nil : .spring(duration: isStroking ? 0.2 : 0.35, bounce: 0.4), value: magnification)
        }
        // Red alone marks a mistake; with Differentiate Without Color, add a shape too.
        .overlay(alignment: .topTrailing) {
            if differentiateWithoutColor && ctx.isMarkedWrong {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: size * 0.22))
                    .foregroundStyle(.red)
                    .padding(size * 0.05)
                    .accessibilityHidden(true)
            }
        }
        .accessibilityElement()
        .accessibilityLabel(accessibilityText)
        .accessibilityAddTraits(ctx.isSelected ? [.isSelected, .isButton] : .isButton)
        .accessibilityAction { game.tapCell(cell) }
    }

    static func digitFont(given: Bool, size: CGFloat) -> Font {
        .system(size: size * 0.62, weight: given ? .semibold : .regular, design: .rounded)
    }

    var background: Color {
        let t = CellTint(colorScheme: colorScheme, contrast: contrast)
        return switch ctx.fill {
        case .none: .clear
        case .hintWrong, .clash: .red.opacity(t.hint)
        case .hintPlacement: .green.opacity(t.hint)
        case .hintCell: .yellow.opacity(t.hint)
        case .hintHouse, .inSpotlight: .yellow.opacity(t.hintHouse)
        case .conflict, .clashHouse: .red.opacity(t.conflict)
        case .selected: theme.accent.opacity(t.selected)
        case .peer: theme.accent.opacity(t.peer)
        case .sameDigit: theme.accent.opacity(t.sameDigit)
        case .noteDigit: theme.accent.opacity(t.noteDigit)
        case .player(let h): h.color.opacity(t.player)
        case .outsideSpotlight: .gray.opacity(t.outside)
        }
    }

    /// How much the cell's contents grow under the highlight's glass.
    var magnification: CGFloat {
        switch ctx.glass {
        case .value: 1.15
        case .note: 1.08
        case nil: 1
        }
    }

    var valueColor: Color {
        if ctx.isGiven { return .primary }
        return ctx.isMarkedWrong ? .red : theme.accent
    }

    var accessibilityText: String {
        let pos = "Row \(cell / 9 + 1), column \(cell % 9 + 1)"
        let color = ctx.highlight.map { ", highlighted \($0.name.lowercased())" } ?? ""
        return base(pos) + color + (ctx.isInSpotlight ? ", in focus" : "")
    }

    func base(_ pos: String) -> String {
        if ctx.value != 0 { return "\(pos), \(ctx.value)\(ctx.isGiven ? ", given" : "")\(ctx.isMarkedWrong ? ", mistake" : "")" }
        let n = Mask.digits(ctx.notes.notes)
        let kind = ctx.notes.isCentered ? "centered notes" : "notes"
        if n.isEmpty { return "\(pos), empty" }
        let clashing = Mask.digits(ctx.notes.clashing)
        let mistakes = clashing.isEmpty ? "" : ", mistake \(clashing.map(String.init).joined(separator: " "))"
        return "\(pos), \(kind) \(n.map(String.init).joined(separator: " "))\(mistakes)"
    }
}
