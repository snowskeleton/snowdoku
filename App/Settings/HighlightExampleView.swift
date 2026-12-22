import SwiftUI

/// Settings → Highlighting: a small board under each toggle showing what it shades, in the board's
/// own tints. The same position each time: the middle cell (a 5) is selected.
struct HighlightExampleView: View {
    @Environment(\.theme) private var theme
    enum Kind { case peers, sameDigit, notes }
    let kind: Kind
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast

    static let solution = Array("534678912672195348198342567859761423426853791713924856961537284287419635345286179")
    /// Which cells are filled in ("x"); the rest are empty.
    static let shown = Array("x.x..x..x.x.x.x.x...x.x..x.x...x.x.x..x.x.x..x.x.x...x.x.xx.x...x...x.x.x.xx..x.x")
    static let selected = 40
    static var digit: Int { value(selected)! }

    static func value(_ i: Int) -> Int? {
        shown[i] == "x" || i == selected ? Int(String(solution[i])) : nil
    }

    /// The digits that fit in an empty cell, given the filled ones: its notes in the picture.
    static func candidates(_ i: Int) -> [Int] {
        let r = i / 9, c = i % 9
        var used = Set<Int>()
        for j in 0..<81 {
            let rj = j / 9, cj = j % 9
            if rj == r || cj == c || (rj / 3 == r / 3 && cj / 3 == c / 3), let v = value(j) { used.insert(v) }
        }
        return (1...9).filter { !used.contains($0) }
    }

    static func isPeer(_ i: Int) -> Bool {
        let r = i / 9, c = i % 9, sr = selected / 9, sc = selected % 9
        return r == sr || c == sc || (r / 3 == sr / 3 && c / 3 == sc / 3)
    }

    var body: some View {
        Canvas { ctx, size in draw(&ctx, size: size) }
            .aspectRatio(1, contentMode: .fit)
            .frame(maxWidth: 240)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .accessibilityElement()
            .accessibilityLabel(label)
    }

    var label: String {
        switch kind {
        case .peers: "A board with the middle cell picked. Its row, column and box are shaded."
        case .sameDigit: "A board with a 5 picked. Every 5 is shaded."
        case .notes: "A board with a 5 picked. Every empty cell with 5 in its notes is shaded."
        }
    }

    func draw(_ ctx: inout GraphicsContext, size: CGSize) {
        let cell = min(size.width, size.height) / 9
        let tint = CellTint(colorScheme: colorScheme, contrast: contrast)
        let d = Self.digit
        func rect(_ i: Int) -> CGRect { CGRect(x: Double(i % 9) * cell, y: Double(i / 9) * cell, width: cell, height: cell) }

        for i in 0..<81 {
            var opacity: Double?
            if i == Self.selected { opacity = tint.selected }
            else {
                switch kind {
                case .peers: if Self.isPeer(i) { opacity = tint.peer }
                case .sameDigit: if Self.value(i) == d { opacity = tint.sameDigit }
                case .notes: if Self.value(i) == nil && Self.candidates(i).contains(d) { opacity = tint.noteDigit }
                }
            }
            if let opacity { ctx.fill(Path(rect(i)), with: .color(theme.accent.opacity(opacity))) }
        }

        var thin = Path(), thick = Path()
        for k in 0...9 {
            let x = Double(k) * cell
            var v = Path(); v.move(to: CGPoint(x: x, y: 0)); v.addLine(to: CGPoint(x: x, y: 9 * cell))
            var h = Path(); h.move(to: CGPoint(x: 0, y: x)); h.addLine(to: CGPoint(x: 9 * cell, y: x))
            if k % 3 == 0 { thick.addPath(v); thick.addPath(h) } else { thin.addPath(v); thin.addPath(h) }
        }
        ctx.stroke(thin, with: .color(.primary.opacity(0.25)), lineWidth: 0.5)
        ctx.stroke(thick, with: .color(.primary.opacity(0.85)), lineWidth: 1.5)
        ctx.stroke(Path(rect(Self.selected).insetBy(dx: 1, dy: 1)), with: .color(theme.accent), lineWidth: 2)

        for i in 0..<81 {
            let r = rect(i)
            if let v = Self.value(i) {
                ctx.draw(Text(verbatim: "\(v)").font(.system(size: cell * 0.6, weight: .semibold, design: .rounded)).foregroundStyle(.primary),
                         at: CGPoint(x: r.midX, y: r.midY))
            } else if kind == .notes {
                // Notes only in the notes picture, with the picked digit's in bold.
                for n in Self.candidates(i) {
                    let p = CGPoint(x: r.minX + (Double((n - 1) % 3) + 0.5) / 3 * cell, y: r.minY + (Double((n - 1) / 3) + 0.5) / 3 * cell)
                    let text = Text(verbatim: "\(n)").font(.system(size: cell * 0.26, weight: n == d ? .bold : .regular))
                    ctx.draw(n == d ? text.foregroundStyle(theme.accent) : text.foregroundStyle(.secondary), at: p)
                }
            }
        }
    }
}
