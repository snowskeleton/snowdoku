import SwiftUI
import SudokuCore

/// The highlighted digit's cells as Liquid Glass (iOS / macOS 26): each cell a squircle, and cells
/// side by side in the same box joined into one rounded shape (never across a box line). Shapes pop in with a spring, rippling out from the
/// selected cell, and shrink away when another digit is picked. Earlier systems tint the cells instead.
struct GlassHighlights: View {
    let game: Game
    let ctx: BoardContext
    let side: CGFloat
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast

    static var isAvailable: Bool {
        if #available(iOS 26, macOS 26, *) { return true }
        return false
    }

    enum Kind { case value, note }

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
                ForEach(regions) { r in
                    Color.clear
                        // Half the flat tint's strength, so the glass reads clear.
                        .glassEffect(.regular.tint(.accentColor.opacity((r.kind == .value ? t.sameDigit : t.noteDigit) * 0.5)),
                                     in: CellRegionShape(cells: r.cells))
                        .transition(.scale(scale: 0.4, anchor: r.anchor).combined(with: .opacity)
                            .animation(.spring(duration: 0.4, bounce: 0.4).delay(r.delay)))
                }
            }
            .frame(width: side, height: side)
            .allowsHitTesting(false)
        }
    }

    var regions: [Region] {
        let d = ctx.highlightDigit
        guard d != 0, !ctx.hintOnBoard else { return [] }
        var values: Set<Int> = [], notes: Set<Int> = []
        for c in 0..<81 {
            let v = game.value(c)
            if ctx.highlightSame && v == d { values.insert(c) }
            else if ctx.highlightNotes && v == 0 && game.notes[c] & Mask.bit(d) != 0 { notes.insert(c) }
        }
        let origin = ctx.selected ?? 40
        func distance(_ c: Int) -> Double { hypot(Double(c / 9 - origin / 9), Double(c % 9 - origin % 9)) }
        return [(values, Kind.value), (notes, Kind.note)].flatMap { cells, kind in
            Self.components(cells).map { group in
                let rows = group.map { $0 / 9 }, cols = group.map { $0 % 9 }
                let anchor = UnitPoint(x: Double(cols.min()! + cols.max()! + 1) / 18, y: Double(rows.min()! + rows.max()! + 1) / 18)
                return Region(id: "\(d)\(kind)" + group.sorted().map(String.init).joined(separator: ","),
                              cells: group, kind: kind, delay: (group.map(distance).min() ?? 0) * 0.025, anchor: anchor)
            }
        }
    }

    /// Groups of cells joined side to side within a box.
    static func components(_ cells: Set<Int>) -> [Set<Int>] {
        var left = cells, groups: [Set<Int>] = []
        while let start = left.first {
            var group: Set<Int> = [start], stack = [start]
            left.remove(start)
            while let c = stack.popLast() {
                var near: [Int] = []
                let r = c / 9, col = c % 9
                if r % 3 > 0 { near.append(c - 9) }
                if r % 3 < 2 { near.append(c + 9) }
                if col % 3 > 0 { near.append(c - 1) }
                if col % 3 < 2 { near.append(c + 1) }
                for n in near where left.contains(n) { left.remove(n); group.insert(n); stack.append(n) }
            }
            groups.append(group)
        }
        return groups
    }
}
