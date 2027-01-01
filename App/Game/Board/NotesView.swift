import SwiftUI
import SudokuCore

struct NotesView: View {
    @Environment(\.theme) private var theme
    let game: Game
    let cell: Int
    let ctx: BoardContext
    let size: CGFloat
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        if game.drawsCentered(cell, ctx.notation) { centeredNotes } else { grid }
    }

    /// Each digit in its own spot: 1 top left … 9 bottom right, drawn a little in from the cell's edges.
    /// A hint's boxes sit under the digits, a bit wider than the spacing between them, so a box leaves its
    /// digit some room and stays clear of the cell's edge.
    var grid: some View {
        ZStack {
            // Boxes of one opacity are drawn opaque and faded together, so where two neighbours
            // overlap the tint doesn't double up.
            ForEach(boxGroups, id: \.alpha) { group in
                ZStack {
                    ForEach(group.boxes, id: \.digit) { box in
                        RoundedRectangle(cornerRadius: size * 0.07)
                            .fill(Self.split(box.colors))
                            .frame(width: gridBox, height: gridBox)
                            .position(spot(box.digit))
                    }
                }
                .compositingGroup()
                .opacity(group.alpha)
            }
            ForEach(1...9, id: \.self) { d in
                note(d, shown: isShown(d), fontSize: size * 0.27, centered: false)
                    .position(spot(d))
            }
        }
        .frame(width: size, height: size)
    }

    /// The distance between grid notes' centres: a third of the cell, less the pull toward the middle.
    var gridPitch: CGFloat { size * 0.285 }
    /// A grid note's box: a little wider than the pitch, so a digit has room around it.
    var gridBox: CGFloat { size * 0.3 }

    /// Where digit `d`'s note sits in the grid.
    func spot(_ d: Int) -> CGPoint {
        let col = CGFloat((d - 1) % 3 - 1), row = CGFloat((d - 1) / 3 - 1)
        return CGPoint(x: size / 2 + col * gridPitch, y: size / 2 + row * gridPitch)
    }

    /// The shown grid notes' boxes, grouped by opacity.
    var boxGroups: [(alpha: Double, boxes: [(digit: Int, colors: [Color])])] {
        let roles = roles
        var groups: [Double: [(digit: Int, colors: [Color])]] = [:]
        for d in 1...9 where isShown(d) {
            if let (colors, alpha) = noteBox(d, roles, Candidate(cell, d)) { groups[alpha, default: []].append((d, colors)) }
        }
        return groups.keys.sorted().map { (alpha: $0, boxes: groups[$0]!) }
    }

    /// The shown digits side by side in the middle, on two lines past five.
    var centeredNotes: some View {
        let digits = (1...9).filter(isShown)
        let lines = digits.count > 5 ? [Array(digits.prefix((digits.count + 1) / 2)), Array(digits.dropFirst((digits.count + 1) / 2))] : [digits]
        let fontSize = size * (digits.count > 5 ? 0.22 : digits.count > 3 ? 0.24 : 0.28)
        return VStack(spacing: 0) {
            ForEach(lines.indices, id: \.self) { i in
                HStack(spacing: size * 0.01) {
                    ForEach(lines[i], id: \.self) { d in note(d, shown: true, fontSize: fontSize, centered: true) }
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

    /// `centered`: drawn centered (a Center note, or few notes under Auto), worked out once in `body`
    /// because `Game.drawsCentered` looks at the cell's houses.
    func note(_ d: Int, shown: Bool, fontSize: CGFloat, centered: Bool) -> some View {
        let cand = Candidate(cell, d)
        let roles = roles
        let font = Font.system(size: fontSize, weight: noteWeight(d, roles), design: .rounded)
        let style = Self.split(noteColors(d, roles, cand))
        return Text(shown ? "\(d)" : " ")
            .font(font)
            .strikethrough(ctx.hintElims.contains(cand), color: .red)
            // Restored notes are green; underline them too when color can't be relied on.
            .underline(differentiateWithoutColor && ctx.hintMissing.contains(cand), color: .green)
            .foregroundStyle(style)
            // While it's dealt, `DealView` draws it, right here.
            .opacity(ctx.isDealt(cand) ? 0 : 1)
            // A grid note's box is drawn under the grid (`boxGroups`); a centered one hugs the digit.
            .frame(width: centered ? nil : gridBox, height: centered ? nil : gridBox)
            .padding(.horizontal, centered ? size * 0.015 : 0)
            .background(centered ? noteBackground(d, roles, cand) : AnyShapeStyle(.clear), in: RoundedRectangle(cornerRadius: size * 0.06))
            .overlay { if isGhost(d) { ghostOutline } }
            .overlay {
                if ctx.isDealt(cand) {
                    Color.clear.anchorPreference(key: DealtNote.Key.self, value: .center) { [cand: DealtNote(centre: $0, font: font, style: style)] }
                }
            }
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
        return (roles[d] != nil || (ctx.highlightNotes && d == ctx.highlightDigit)) ? .heavy : .medium
    }

    /// A note's color, or two when it's in two of a hint's patterns.
    func noteColors(_ d: Int, _ roles: [Int: Highlight.Role], _ cand: Candidate) -> [Color] {
        if ctx.hintElims.contains(cand) || ctx.clashingNotes[cell] & Mask.bit(d) != 0 { return [.red] }
        if ctx.hintMissing.contains(cand) { return [.green] }
        // The cause of the guide's rays, in their colors.
        if let colors = ctx.rayNotes[cand] { return colors }
        if isGhost(d) { return [.secondary.opacity(0.55)] }
        if roles[d] != nil { return [.primary] }
        if ctx.highlightNotes && d == ctx.highlightDigit { return [theme.accent] }
        return [.secondary]
    }

    func noteBackground(_ d: Int, _ roles: [Int: Highlight.Role], _ cand: Candidate) -> AnyShapeStyle {
        noteBox(d, roles, cand).map { AnyShapeStyle(Self.split($0.colors).opacity($0.alpha)) } ?? AnyShapeStyle(.clear)
    }

    /// The tint behind a note, and how strong: a hint's role, a ray's cause (the tints of two), a ghost.
    func noteBox(_ d: Int, _ roles: [Int: Highlight.Role], _ cand: Candidate) -> (colors: [Color], alpha: Double)? {
        if let role = roles[d] { return ([role.color], 0.45) }
        if let colors = ctx.rayNotes[cand] { return (colors, 0.2) }
        if isGhost(d) { return ([Highlight.Role.ghost.color], 0.15) }
        return nil
    }

    /// One color, or several split along the diagonal.
    static func split(_ colors: [Color]) -> AnyShapeStyle {
        guard colors.count > 1 else { return AnyShapeStyle(colors[0]) }
        let share = 1 / Double(colors.count)
        let stops = colors.enumerated().flatMap { i, color in
            [Gradient.Stop(color: color, location: Double(i) * share), Gradient.Stop(color: color, location: Double(i + 1) * share)]
        }
        return AnyShapeStyle(LinearGradient(stops: stops, startPoint: .topLeading, endPoint: .bottomTrailing))
    }
}
