import SwiftUI
import SudokuCore

/// The highlighted digit's cells as Liquid Glass (iOS / macOS 26): each cell a squircle, and cells
/// side by side in the same box joined into one piece (never across a box line). Picking a digit pops
/// its glass in box by box, rippling out from the selected cell, each cell a bubble growing from its
/// own centre that joins its neighbours as they meet; picking another shrinks them away. While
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
        guard ctx.glass, d != 0, !ctx.hintOnBoard, !ctx.isDealt(Candidate(c, d)) else { return nil }
        let v = game.value(c)
        if ctx.highlightSame && v == d { return .value }
        if ctx.highlightNotes && v == 0 && game.notes[c] & Mask.bit(d) != 0 { return .note }
        return nil
    }

    /// One box's cells of one kind. Its identity is the kind and box, not the digit or the cells, so
    /// picking another digit changes the cells inside it: the old digit's cells shrink to their
    /// centres while the new digit's grow from theirs, and none of it is replaced as a whole. (With
    /// Reduce Motion the digit is part of it too, so a new digit's glass fades in as a new piece.)
    struct Region: Identifiable {
        let id: String
        let digit: Int
        let cells: Set<Int>
        let kind: Kind
        let delay: Double
    }

    var body: some View {
        if #available(iOS 26, macOS 26, *) {
            let t = CellTint(colorScheme: colorScheme, contrast: contrast)
            ZStack {
                // Under a drag, glass keeps up with the finger: each cell pops in quickly and at once,
                // so the stroke is drawn by the time the finger lifts.
                let live = game.isStroking
                let spring = Animation.spring(duration: live ? 0.2 : 0.35, bounce: 0.3)
                ForEach(regions) { r in
                    GlassTiles(presence: CellPresence(r.cells),
                               tint: theme.accent.opacity((r.kind == .value ? t.sameDigit : t.noteDigit) * Self.tintShare), side: side)
                        // A new digit ripples out box by box from the selected cell; a cell changing
                        // under the same digit moves at once. The inner one wins when both change.
                        .animation(reduceMotion ? nil : live ? spring : spring.delay(r.delay), value: r.digit)
                        .animation(reduceMotion ? nil : spring, value: r.cells)
                        .transition(AnyTransition.opacity.animation(.easeInOut(duration: live ? 0.1 : 0.2)))
                }
            }
            .frame(width: side, height: side)
            .allowsHitTesting(false)
        }
    }

    var regions: [Region] {
        let d = ctx.highlightDigit
        var cells: [String: Set<Int>] = [:]
        for c in 0..<81 {
            guard let kind = Self.kind(of: c, game: game, ctx: ctx) else { continue }
            cells["\(kind)-\(Self.box(of: c))", default: []].insert(c)
        }
        let origin = ctx.selected ?? 40
        var regions: [Region] = []
        for kind in [Kind.value, .note] {
            for box in 0..<9 {
                let inside = cells["\(kind)-\(box)"] ?? []
                // An empty piece stays, so its cells can shrink away; Reduce Motion fades pieces instead.
                if reduceMotion && inside.isEmpty { continue }
                let centre = (box / 3 * 3 + 1) * 9 + box % 3 * 3 + 1
                let distance = hypot(Double(centre / 9 - origin / 9), Double(centre % 9 - origin % 9))
                regions.append(Region(id: reduceMotion ? "\(d)-\(kind)-\(box)" : "\(kind)-\(box)",
                                      digit: d, cells: inside, kind: kind, delay: distance * 0.025))
            }
        }
        return regions
    }

    static func box(of c: Int) -> Int { (c / 27) * 3 + (c % 9) / 3 }
}
