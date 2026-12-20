import SwiftUI

/// Draws a `SmartEntryPracticeBoard` the way `SmartEntryDemoView` draws a demo (a row of the
/// board, the notes pad under it) and takes the player's taps on cells and keys.
struct SmartEntryPracticeBoardView: View {
    @Environment(\.theme) private var theme
    @Binding var board: SmartEntryPracticeBoard
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        GeometryReader { geo in
            let cell = geo.size.width / 9
            VStack(alignment: .leading, spacing: 0) {
                row(cell)
                Text("Notes pad")
                    .font(.system(size: cell * 0.26, weight: .medium))
                    .foregroundStyle(.secondary)
                    .padding(.leading, cell * 0.05)
                    .frame(height: cell * 0.6, alignment: .bottom)
                    .padding(.bottom, cell * 0.05)
                    .accessibilityHidden(true)
                pad(cell)
            }
        }
        .aspectRatio(SmartEntryDemo.width / SmartEntryDemo.height, contentMode: .fit)
        .frame(maxWidth: 46 * SmartEntryDemo.width)
        .frame(maxWidth: .infinity)
        .animation(.snappy(duration: 0.28), value: board)
    }

    func row(_ cell: CGFloat) -> some View {
        HStack(spacing: 0) {
            ForEach(0..<9, id: \.self) { c in
                cellView(c, size: cell)
                    .frame(width: cell, height: cell)
                    .contentShape(Rectangle())
                    .onTapGesture { board.tapCell(c) }
                    .onLongPressGesture(minimumDuration: 0.4) { board.holdCell(c) }
                    .accessibilityElement()
                    .accessibilityLabel(label(c))
                    .accessibilityAddTraits(board.selected == c ? [.isButton, .isSelected] : .isButton)
                    .accessibilityAction { board.tapCell(c) }
                    .accessibilityAction(named: "Enter as digit") { board.holdCell(c) }
            }
        }
        .overlay { gridLines(cell) }
    }

    func cellView(_ c: Int, size: CGFloat) -> some View {
        let tint = CellTint(colorScheme: colorScheme, contrast: contrast)
        return ZStack {
            Rectangle().fill(background(c, tint))
            Rectangle()
                .fill(theme.accent)
                .keyframeAnimator(initialValue: 0.0, trigger: board.lastEntry == c ? board.entries : 0) { content, glow in
                    content.opacity(glow)
                } keyframes: { _ in
                    LinearKeyframe(0.5, duration: 0.08)
                    CubicKeyframe(0.5, duration: 0.15)
                    CubicKeyframe(0, duration: 1.0)
                }
            if board.selected == c {
                Rectangle().strokeBorder(theme.accent, lineWidth: max(2, size * 0.05))
            }
            if let v = board.value(c) {
                Text("\(v)")
                    .font(.system(size: size * 0.62, weight: board.givens[c] != nil ? .semibold : .regular, design: .rounded))
                    .foregroundStyle(board.givens[c] != nil ? Color.primary : theme.accent)
                    .transition(.scale(scale: 0.4).combined(with: .opacity))
            } else {
                notes(c, size: size)
            }
        }
    }

    func notes(_ c: Int, size: CGFloat) -> some View {
        let shown = board.notes[c] ?? []
        return VStack(spacing: 0) {
            ForEach(0..<3, id: \.self) { r in
                HStack(spacing: 0) {
                    ForEach(1...3, id: \.self) { k in
                        let d = r * 3 + k
                        ZStack {
                            if shown.contains(d) {
                                Text("\(d)")
                                    .font(.system(size: size * 0.27, weight: d == board.armed ? .bold : .regular))
                                    .foregroundStyle(d == board.armed ? theme.accent : Color.secondary)
                                    .transition(.asymmetric(insertion: .scale(scale: 0.4).combined(with: .opacity),
                                                            removal: .scale(scale: 1.8).combined(with: .opacity)))
                            }
                        }
                        .frame(width: size / 3, height: size / 3)
                    }
                }
            }
        }
    }

    func background(_ c: Int, _ tint: CellTint) -> Color {
        if board.selected == c { return theme.accent.opacity(tint.selected) }
        if let a = board.armed {
            if board.value(c) == a { return theme.accent.opacity(tint.sameDigit) }
            if board.notes[c]?.contains(a) == true { return theme.accent.opacity(tint.noteDigit) }
            return .clear
        }
        return board.selected != nil ? theme.accent.opacity(tint.peer) : .clear
    }

    func gridLines(_ cell: CGFloat) -> some View {
        Canvas { ctx, size in
            var thin = Path(), thick = Path()
            for i in 0...9 {
                var p = Path()
                p.move(to: CGPoint(x: CGFloat(i) * cell, y: 0)); p.addLine(to: CGPoint(x: CGFloat(i) * cell, y: cell))
                if i % 3 == 0 { thick.addPath(p) } else { thin.addPath(p) }
            }
            ctx.stroke(thin, with: .color(.primary.opacity(0.25)), lineWidth: 0.5)
            ctx.stroke(thick, with: .color(.primary.opacity(0.85)), lineWidth: 2)
            ctx.stroke(Path(CGRect(x: 0, y: 0, width: 9 * cell, height: cell)), with: .color(.primary.opacity(0.85)), lineWidth: 2)
        }
        .allowsHitTesting(false)
    }

    func pad(_ cell: CGFloat) -> some View {
        HStack(spacing: 0) {
            ForEach(1...9, id: \.self) { d in
                let armed = d == board.armed
                Button { board.tapKey(d) } label: {
                    GeometryReader { key in
                        Text("\(d)")
                            .font(.system(size: cell * 0.3, weight: .semibold))
                            .foregroundStyle(armed ? Color.white : Color.primary)
                            .position(x: (CGFloat((d - 1) % 3) + 0.5) / 3 * key.size.width,
                                      y: (CGFloat((d - 1) / 3) + 0.5) / 3 * key.size.height)
                    }
                    .frame(width: cell * 0.88, height: cell * SmartEntryDemo.keyHeight)
                    .background(armed ? theme.accent : Color.primary.opacity(0.08),
                                in: RoundedRectangle(cornerRadius: cell * 0.16))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .frame(width: cell)
                .accessibilityLabel("\(d), notes")
                .accessibilityAddTraits(armed ? .isSelected : [])
            }
        }
    }

    func label(_ c: Int) -> String {
        if let v = board.value(c) { return "Practice cell \(c + 1), \(v)" }
        let n = (board.notes[c] ?? []).sorted().map(String.init).joined(separator: " ")
        return n.isEmpty ? "Practice cell \(c + 1), empty" : "Practice cell \(c + 1), notes \(n)"
    }
}
