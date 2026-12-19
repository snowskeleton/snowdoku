import SwiftUI
import SudokuCore

struct NotesView: View {
    let game: Game
    let cell: Int
    let ctx: BoardContext
    let size: CGFloat
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        if centered { centeredNotes } else { grid }
    }

    /// Each digit in its own spot: 1 top left … 9 bottom right.
    var grid: some View {
        VStack(spacing: 0) {
            ForEach(0..<3, id: \.self) { r in
                HStack(spacing: 0) {
                    ForEach(1...3, id: \.self) { k in
                        let d = r * 3 + k
                        note(d, shown: isShown(d), fontSize: size * 0.27)
                    }
                }
            }
        }
    }

    /// The shown digits side by side in the middle, on two lines past five.
    var centeredNotes: some View {
        let digits = (1...9).filter(isShown)
        let lines = digits.count > 5 ? [Array(digits.prefix((digits.count + 1) / 2)), Array(digits.dropFirst((digits.count + 1) / 2))] : [digits]
        let fontSize = size * (digits.count > 5 ? 0.22 : digits.count > 3 ? 0.24 : 0.28)
        return VStack(spacing: 0) {
            ForEach(lines.indices, id: \.self) { i in
                HStack(spacing: size * 0.01) {
                    ForEach(lines[i], id: \.self) { d in note(d, shown: true, fontSize: fontSize) }
                }
            }
        }
        .frame(width: size, height: size)
    }

    func isShown(_ d: Int) -> Bool {
        let cand = Candidate(cell, d)
        return game.notes[cell] & Mask.bit(d) != 0 || roles[d] != nil || ctx.hintElims.contains(cand) || ctx.hintMissing.contains(cand) || isGhost(d)
            // A ray's cause: a mark or lock the drawing names, noted or not.
            || ctx.rayNotes[cand] != nil
    }

    /// A digit the hint's pattern counts on that this cell has lost: drawn faint, in a dashed outline.
    func isGhost(_ d: Int) -> Bool { game.notes[cell] & Mask.bit(d) == 0 && ctx.hintGhosts.contains(Candidate(cell, d)) }

    var roles: [Int: Highlight.Role] { ctx.hintRoles[cell] ?? [:] }

    /// Drawn centered: a Center note, or few notes under Auto.
    var centered: Bool { game.drawsCentered(cell) }

    func note(_ d: Int, shown: Bool, fontSize: CGFloat) -> some View {
        let cand = Candidate(cell, d)
        let roles = roles
        return Text(shown ? "\(d)" : " ")
            .font(.system(size: fontSize, weight: noteWeight(d, roles), design: .rounded))
            .strikethrough(ctx.hintElims.contains(cand), color: .red)
            // Restored notes are green; underline them too when color can't be relied on.
            .underline(differentiateWithoutColor && ctx.hintMissing.contains(cand), color: .green)
            .foregroundStyle(noteColor(d, roles, cand))
            // A grid note fills its third of the cell (so a hint's role tint does); a centered one hugs the digit.
            .frame(width: centered ? nil : size / 3, height: centered ? nil : size / 3)
            .padding(.horizontal, centered ? size * 0.015 : 0)
            .background(noteBackground(d, roles, cand), in: RoundedRectangle(cornerRadius: size * 0.06))
            .overlay { if isGhost(d) { ghostOutline } }

    }

    /// The dashed outline around a ghost note, in the pattern's color (deepened in light mode,
    /// where plain yellow dashes vanish on the hint's yellow house tint).
    var ghostOutline: some View {
        let yellow = Highlight.Role.ghost.color
        return RoundedRectangle(cornerRadius: size * 0.06)
            .strokeBorder(colorScheme == .dark ? yellow : yellow.mix(with: .orange, by: 0.6), style: StrokeStyle(lineWidth: max(1, size * 0.025), dash: [size * 0.05, size * 0.035]))
            .padding(size * 0.01)
            .accessibilityHidden(true)
    }

    func noteWeight(_ d: Int, _ roles: [Int: Highlight.Role]) -> Font.Weight {
        if isGhost(d) { return .regular }
        if ctx.rayNotes[Candidate(cell, d)] != nil { return .heavy }
        return (roles[d] != nil || (ctx.highlightNotes && d == ctx.highlightDigit)) ? .heavy : .regular
    }

    func noteColor(_ d: Int, _ roles: [Int: Highlight.Role], _ cand: Candidate) -> Color {
        if ctx.hintElims.contains(cand) || ctx.clashingNotes[cell] & Mask.bit(d) != 0 { return .red }
        if ctx.hintMissing.contains(cand) { return .green }
        // The cause of one of the guide's rays, in the ray's color.
        if let color = ctx.rayNotes[cand] { return color }
        if isGhost(d) { return .secondary.opacity(0.55) }
        if roles[d] != nil { return .primary }
        if ctx.highlightNotes && d == ctx.highlightDigit { return .accentColor }
        return .secondary
    }

    func noteBackground(_ d: Int, _ roles: [Int: Highlight.Role], _ cand: Candidate) -> Color {
        if let role = roles[d] { return role.color.opacity(0.45) }
        if let color = ctx.rayNotes[cand] { return color.opacity(0.2) }
        if isGhost(d) { return Highlight.Role.ghost.color.opacity(0.15) }
        return .clear
    }
}
