import SwiftUI
import SudokuCore

struct CellView: View {
    @Environment(\.theme) private var theme
    let game: Game
    let cell: Int
    let ctx: BoardContext
    let size: CGFloat
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let v = game.value(cell)
        ZStack {
            Rectangle().fill(background(v))
            // The selected cell gets an outline too, so it stands out from same-digit tints.
            if ctx.isSelected(cell) {
                Rectangle()
                    .strokeBorder(theme.accent, lineWidth: max(2, size * 0.05))
                    .allowsHitTesting(false)
            }
            // A flash (a completed digit, an auto-completed cell) snaps on and fades slowly.
            Rectangle()
                .fill(theme.accent)
                .keyframeAnimator(initialValue: 0.0, trigger: game.flashes[cell]) { content, glow in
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
                    .font(Self.digitFont(given: game.isGiven(cell), size: size))
                    .foregroundStyle(valueColor(v))
                    // Outside a spotlight digits stay readable (they're the clues) but step back,
                    // except the highlighted digit, which is what the player scans for.
                    .opacity(isContext && v != ctx.highlightDigit ? 0.55 : 1)
            } else {
                NotesView(game: game, cell: cell, ctx: ctx, size: size)
            }
            }
            // While they're dealt, `DealView` draws them.
            .opacity(ctx.dealing.contains(cell) ? 0 : 1)
            // Only the size springs; the contents (a note turning bold, its color) change at once,
            // so they never trail the lens.
            .transaction { $0.animation = nil }
            .scaleEffect(magnification)
            // With Reduce Motion the lens doesn't spring: the size just changes. Under a drag it springs
            // quickly, keeping up with the glass.
            .animation(reduceMotion ? nil : .spring(duration: game.isStroking ? 0.2 : 0.35, bounce: 0.4), value: magnification)
        }
        // Red alone marks a mistake; with Differentiate Without Color, add a shape too.
        .overlay(alignment: .topTrailing) {
            if differentiateWithoutColor && isMarkedWrong {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: size * 0.22))
                    .foregroundStyle(.red)
                    .padding(size * 0.05)
                    .accessibilityHidden(true)
            }
        }
        .accessibilityElement()
        .accessibilityLabel(accessibilityText(v))
        .accessibilityAddTraits(ctx.isSelected(cell) ? [.isSelected, .isButton] : .isButton)
        .accessibilityAction { game.tapCell(cell) }
    }

    static func digitFont(given: Bool, size: CGFloat) -> Font {
        .system(size: size * 0.62, weight: given ? .semibold : .regular, design: .rounded)
    }

    func background(_ v: Int) -> Color {
        let t = CellTint(colorScheme: colorScheme, contrast: contrast)
        if ctx.hintWrong.contains(cell) { return .red.opacity(t.hint) }
        if ctx.hintPlacements.contains(where: { $0.cell == cell }) { return .green.opacity(t.hint) }
        if let roles = ctx.hintRoles[cell], roles[0] != nil { return .yellow.opacity(t.hint) }
        if ctx.clash == cell { return .red.opacity(t.hint) }
        if ctx.isSelected(cell) && !ctx.hintOnBoard { return theme.accent.opacity(t.selected) }
        if ctx.conflicts.contains(cell) { return .red.opacity(t.conflict) }
        // The player's colors give way only to a hint's, so the two never mix.
        if !ctx.hintOnBoard, let h = game.highlight(cell) { return h.color.opacity(t.player) }
        if ctx.highlightDigit != 0 && !ctx.glass && !ctx.dealing.contains(cell) {
            if ctx.highlightSame && v == ctx.highlightDigit { return theme.accent.opacity(t.sameDigit) }
            if ctx.highlightNotes && v == 0 && game.notes[cell] & Mask.bit(ctx.highlightDigit) != 0 { return theme.accent.opacity(t.noteDigit) }
        }
        if ctx.hintHouses.contains(cell) { return .yellow.opacity(t.hintHouse) }
        if ctx.clashHouse.contains(cell) { return .red.opacity(t.conflict) }
        if let sp = ctx.spotlight { return sp.contains(cell) ? .yellow.opacity(t.hintHouse) : .gray.opacity(t.outside) }
        if ctx.highlightPeers && ctx.peers.contains(cell) { return theme.accent.opacity(t.peer) }
        return .clear
    }

    /// How much the cell's contents grow under the highlight's glass.
    var magnification: CGFloat {
        switch GlassHighlights.kind(of: cell, game: game, ctx: ctx) {
        case .value: 1.15
        case .note: 1.08
        case nil: 1
        }
    }

    /// Outside the spotlight: context the player reads but can't change.
    var isContext: Bool { ctx.spotlight.map { !$0.contains(cell) } ?? false }

    /// Shown in red: a conflicting or wrong entry, or a cell a hint flagged as wrong.
    var isMarkedWrong: Bool {
        if ctx.hintWrong.contains(cell) { return true }
        guard game.value(cell) != 0, !game.isGiven(cell) else { return false }
        return switch ctx.mistakeMode {
        case .solution: game.isWrong(cell) && !game.isUnrevealed(cell)
        case .conflicts: ctx.conflicts.contains(cell)
        case .off: false
        }
    }

    func valueColor(_ v: Int) -> Color {
        if game.isGiven(cell) { return .primary }
        return isMarkedWrong ? .red : theme.accent
    }

    func accessibilityText(_ v: Int) -> String {
        let pos = "Row \(cell / 9 + 1), column \(cell % 9 + 1)"
        let color = game.highlight(cell).map { ", highlighted \($0.name.lowercased())" } ?? ""
        return base(pos, v) + color + (ctx.spotlight?.contains(cell) == true ? ", in focus" : "")
    }

    func base(_ pos: String, _ v: Int) -> String {
        if v != 0 { return "\(pos), \(v)\(game.isGiven(cell) ? ", given" : "")\(isMarkedWrong ? ", mistake" : "")" }
        let n = Mask.digits(game.notes[cell])
        let kind = game.drawsCentered(cell, ctx.notation) ? "centered notes" : "notes"
        if n.isEmpty { return "\(pos), empty" }
        let clashing = Mask.digits(ctx.clashingNotes[cell])
        let mistakes = clashing.isEmpty ? "" : ", mistake \(clashing.map(String.init).joined(separator: " "))"
        return "\(pos), \(kind) \(n.map(String.init).joined(separator: " "))\(mistakes)"
    }
}
