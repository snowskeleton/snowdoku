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
    /// The highlighted digit, and the cells it's on (`CellContext.glass`).
    let digit: Int
    let cells: [CellContext]
    /// The cell a new digit ripples out from.
    let origin: Int
    /// Under a drag, glass keeps up with the finger: each cell pops in quickly and at once,
    /// so the stroke is drawn by the time the finger lifts.
    let isStroking: Bool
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

    /// The kind of glass the highlighted digit puts on a cell.
    enum Kind: Equatable { case value, note }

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
            let regions = regions
            ZStack {
                ForEach(regions) { r in
                    tiles(r, .glass(theme.accent.opacity((r.kind == .value ? t.sameDigit : t.noteDigit) * Self.tintShare)))
                }
                // Every piece's light in one layer, drawn on the GPU in one pass. A layer for each piece
                // kept the main thread waiting for surfaces to draw them in, every frame.
                ZStack { ForEach(regions) { tiles($0, .light) } }
                    .drawingGroup()
            }
            .frame(width: side, height: side)
            .allowsHitTesting(false)
        }
    }

    @available(iOS 26, macOS 26, *)
    private func tiles(_ r: Region, _ part: GlassTiles.Part) -> some View {
        let spring = Animation.spring(duration: isStroking ? 0.2 : 0.35, bounce: 0.3)
        return GlassTiles(presence: CellPresence(r.cells), part: part, side: side)
            // A new digit ripples out box by box from the selected cell; a cell changing
            // under the same digit moves at once. The inner one wins when both change.
            .animation(reduceMotion ? nil : isStroking ? spring : spring.delay(r.delay), value: r.digit)
            .animation(reduceMotion ? nil : spring, value: r.cells)
            .transition(AnyTransition.opacity.animation(.easeInOut(duration: isStroking ? 0.1 : 0.2)))
    }

    var regions: [Region] {
        var lit: [String: Set<Int>] = [:]
        for c in 0..<81 {
            guard let kind = cells[c].glass else { continue }
            lit["\(kind)-\(Self.box(of: c))", default: []].insert(c)
        }
        var regions: [Region] = []
        for kind in [Kind.value, .note] {
            for box in 0..<9 {
                let inside = lit["\(kind)-\(box)"] ?? []
                // An empty piece stays, so its cells can shrink away (`GlassTiles` draws nothing once they
                // have); Reduce Motion fades pieces instead.
                if reduceMotion && inside.isEmpty { continue }
                let centre = (box / 3 * 3 + 1) * 9 + box % 3 * 3 + 1
                let distance = hypot(Double(centre / 9 - origin / 9), Double(centre % 9 - origin % 9))
                regions.append(Region(id: reduceMotion ? "\(digit)-\(kind)-\(box)" : "\(kind)-\(box)",
                                      digit: digit, cells: inside, kind: kind, delay: distance * 0.025))
            }
        }
        return regions
    }

    nonisolated static func box(of c: Int) -> Int { (c / 27) * 3 + (c % 9) / 3 }
}
