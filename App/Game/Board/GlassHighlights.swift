import SwiftUI
import SudokuCore

/// The highlighted digit's cells as Liquid Glass (iOS / macOS 26): each cell a squircle, and cells
/// side by side in the same box joined into one piece (never across a box line). Picking a digit pops
/// its glass in box by box, rippling out from the selected cell; picking another shrinks it away. While
/// the digit stays, a cell that gains or loses it grows or shrinks alone and the rest stays still.
/// Earlier systems tint the cells instead.
struct GlassHighlights: View {
    @Environment(\.theme) private var theme
    let game: Game
    let ctx: BoardContext
    let side: CGFloat
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast
    /// With Reduce Motion, glass fades in and out instead of popping, rippling or bouncing.
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The setting (Settings → Appearance → Glass, default on); off, the cells are tinted flat.
    static let key = "glassHighlights"

    /// Liquid Glass exists here (iOS / macOS 26), so the setting is offered.
    static var isAvailable: Bool {
        if #available(iOS 26, macOS 26, *) { return true }
        return false
    }

    /// The glass's tint, as a share of the flat tint it replaces, so the glass reads clearer.
    static let tintShare = 0.75

    enum Kind { case value, note }

    /// The kind of glass the highlighted digit puts on a cell, if any.
    static func kind(of c: Int, game: Game, ctx: BoardContext) -> Kind? {
        let d = ctx.highlightDigit
        guard ctx.glass, d != 0, !ctx.hintOnBoard else { return nil }
        let v = game.value(c)
        if ctx.highlightSame && v == d { return .value }
        if ctx.highlightNotes && v == 0 && game.notes[c] & Mask.bit(d) != 0 { return .note }
        return nil
    }

    /// One box's cells of one kind. Its identity is the digit, kind and box, not the cells, so a
    /// change of cells animates inside it instead of replacing it.
    struct Region: Identifiable {
        let id: String
        let cells: Set<Int>
        let kind: Kind
        let delay: Double
        let anchor: UnitPoint
    }

    var body: some View {
        if #available(iOS 26, macOS 26, *) {
            let t = CellTint(colorScheme: colorScheme, contrast: contrast)
            ZStack {
                // Under a drag, glass keeps up with the finger: each cell pops in quickly and at once,
                // so the stroke is drawn by the time the finger lifts.
                let live = game.isStroking
                ForEach(regions) { r in
                    GlassTiles(presence: CellPresence(r.cells),
                               tint: theme.accent.opacity((r.kind == .value ? t.sameDigit : t.noteDigit) * Self.tintShare))
                        .animation(reduceMotion ? nil : .spring(duration: live ? 0.2 : 0.35, bounce: 0.3), value: r.cells)
                        .transition(reduceMotion
                            ? AnyTransition.opacity.animation(.easeInOut(duration: live ? 0.1 : 0.2))
                            : live
                            ? AnyTransition.scale(scale: 0.6, anchor: r.anchor).combined(with: .opacity)
                                .animation(.spring(duration: 0.2, bounce: 0.3))
                            : AnyTransition.scale(scale: 0.4, anchor: r.anchor).combined(with: .opacity)
                                .animation(.spring(duration: 0.4, bounce: 0.4).delay(r.delay)))
                }
            }
            .frame(width: side, height: side)
            .allowsHitTesting(false)
        }
    }

    var regions: [Region] {
        let d = ctx.highlightDigit
        var boxes: [String: (kind: Kind, cells: Set<Int>)] = [:]
        for c in 0..<81 {
            guard let kind = Self.kind(of: c, game: game, ctx: ctx) else { continue }
            let box = (c / 27) * 3 + (c % 9) / 3
            boxes["\(d)-\(kind)-\(box)", default: (kind, [])].cells.insert(c)
        }
        let origin = ctx.selected ?? 40
        func distance(_ c: Int) -> Double { hypot(Double(c / 9 - origin / 9), Double(c % 9 - origin % 9)) }
        return boxes.sorted { $0.key < $1.key }.map { id, g in
            let rows = g.cells.map { $0 / 9 }, cols = g.cells.map { $0 % 9 }
            let anchor = UnitPoint(x: Double(cols.min()! + cols.max()! + 1) / 18, y: Double(rows.min()! + rows.max()! + 1) / 18)
            return Region(id: id, cells: g.cells, kind: g.kind, delay: (g.cells.map(distance).min() ?? 0) * 0.025, anchor: anchor)
        }
    }
}
