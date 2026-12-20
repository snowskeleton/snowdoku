import SwiftUI

/// The grid being imported, for checking against the photo and fixing: tap a cell to select it.
/// Cells the reader wasn't sure of are tinted orange, clashing digits are red, and digits left
/// out as another app's entries show faintly.
struct ImportGridView: View {
    @Environment(\.theme) private var theme
    let draft: ImportDraft

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            let cell = side / 9
            ZStack(alignment: .topLeading) {
                VStack(spacing: 0) {
                    ForEach(0..<9, id: \.self) { r in
                        HStack(spacing: 0) {
                            ForEach(0..<9, id: \.self) { c in
                                cellView(r * 9 + c, size: cell)
                            }
                        }
                    }
                }
                GridLines()
                    .stroke(Color.primary.opacity(0.25), lineWidth: 0.5)
                GridLines(boxesOnly: true)
                    .stroke(Color.primary.opacity(0.85), lineWidth: 2)
            }
            .frame(width: side, height: side)
            .contentShape(Rectangle())
            .onTapGesture(coordinateSpace: .local) { p in
                let r = min(8, max(0, Int(p.y / cell))), c = min(8, max(0, Int(p.x / cell)))
                draft.tap(r * 9 + c)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Imported grid")
    }

    private func cellView(_ i: Int, size: CGFloat) -> some View {
        let v = draft.digits[i]
        let selected = draft.selected == i
        return ZStack {
            Rectangle().fill(background(i))
            if selected {
                Rectangle().strokeBorder(theme.accent, lineWidth: max(2, size * 0.05))
            }
            if v != 0 {
                Text("\(v)")
                    .font(.system(size: size * 0.62, weight: .semibold, design: .rounded))
                    .foregroundStyle(clashes.contains(i) ? Color.red : Color.primary)
            } else if let left = draft.leftOut[i] {
                Text("\(left)")
                    .font(.system(size: size * 0.62, weight: .regular, design: .rounded))
                    .foregroundStyle(.tertiary)
            }
        }
        .frame(width: size, height: size)
        .accessibilityElement()
        .accessibilityLabel(label(i))
        .accessibilityIdentifier("import.cell.\(i)")
        .accessibilityAddTraits(selected ? [.isSelected, .isButton] : .isButton)
        .accessibilityAction { draft.tap(i) }
    }

    private var clashes: Set<Int> {
        if case .clash(let cells, _) = draft.status { cells } else { [] }
    }

    private func background(_ i: Int) -> Color {
        if draft.selected == i { return theme.accent.opacity(0.22) }
        if draft.unsure.contains(i) { return Color.orange.opacity(0.25) }
        if clashes.contains(i) { return Color.red.opacity(0.12) }
        return Color.clear
    }

    private func label(_ i: Int) -> String {
        var s = "Row \(i / 9 + 1), column \(i % 9 + 1), "
        s += draft.digits[i] == 0 ? "empty" : "\(draft.digits[i])"
        if draft.unsure.contains(i) { s += ", check this one" }
        if clashes.contains(i) { s += ", clashes" }
        return s
    }
}
