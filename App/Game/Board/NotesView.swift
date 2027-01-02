import SwiftUI
import SudokuCore

struct NotesView: View, Equatable {
    @Environment(\.theme) private var theme
    let cell: Int
    let ctx: NotesContext
    let size: CGFloat
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @Environment(\.colorScheme) private var colorScheme

    nonisolated static func == (a: NotesView, b: NotesView) -> Bool { a.cell == b.cell && a.size == b.size && a.ctx == b.ctx }

    var body: some View {
        if ctx.isCentered { centeredNotes } else { grid }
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
            // Only the notes there are: a view for every digit of every cell makes the whole board slow.
            ForEach(Mask.digits(ctx.shown), id: \.self) { d in
                note(d, fontSize: size * 0.27, centered: false)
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
        var groups: [Double: [(digit: Int, colors: [Color])]] = [:]
        for d in Mask.digits(ctx.shown) {
            if let (colors, alpha) = noteBox(d) { groups[alpha, default: []].append((d, colors)) }
        }
        return groups.keys.sorted().map { (alpha: $0, boxes: groups[$0]!) }
    }

    /// The shown digits side by side in the middle, on two lines past five.
    var centeredNotes: some View {
        let digits = Mask.digits(ctx.shown)
        let lines = digits.count > 5 ? [Array(digits.prefix((digits.count + 1) / 2)), Array(digits.dropFirst((digits.count + 1) / 2))] : [digits]
        let fontSize = size * (digits.count > 5 ? 0.22 : digits.count > 3 ? 0.24 : 0.28)
        return VStack(spacing: 0) {
            ForEach(lines.indices, id: \.self) { i in
                HStack(spacing: size * 0.01) {
                    ForEach(lines[i], id: \.self) { d in note(d, fontSize: fontSize, centered: true) }
                }
            }
        }
        .frame(width: size, height: size)
    }

    /// A digit the hint's pattern counts on that this cell has lost: drawn faint, in a dashed outline.
    func isGhost(_ d: Int) -> Bool { ctx.ghosts & Mask.bit(d) != 0 }

    /// `centered`: drawn centered (a Center note, or few notes under Auto).
    func note(_ d: Int, fontSize: CGFloat, centered: Bool) -> some View {
        let bit = Mask.bit(d)
        let font = Font.system(size: fontSize, weight: noteWeight(d), design: .rounded)
        let style = Self.split(noteColors(d))
        return Text("\(d)")
            .font(font)
            .strikethrough(ctx.eliminated & bit != 0, color: .red)
            // Restored notes are green; underline them too when color can't be relied on.
            .underline(differentiateWithoutColor && ctx.missing & bit != 0, color: .green)
            .foregroundStyle(style)
            // While it's dealt, `DealView` draws it, right here.
            .opacity(ctx.dealt & bit != 0 ? 0 : 1)
            // A grid note's box is drawn under the grid (`boxGroups`); a centered one hugs the digit.
            .frame(width: centered ? nil : gridBox, height: centered ? nil : gridBox)
            .padding(.horizontal, centered ? size * 0.015 : 0)
            .background(centered ? noteBackground(d) : AnyShapeStyle(.clear), in: RoundedRectangle(cornerRadius: size * 0.06))
            .overlay { if isGhost(d) { ghostOutline } }
            .overlay {
                if ctx.dealt & bit != 0 {
                    Color.clear.anchorPreference(key: DealtNote.Key.self, value: .center) { [Candidate(cell, d): DealtNote(centre: $0, font: font, style: style)] }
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

    func noteWeight(_ d: Int) -> Font.Weight {
        if isGhost(d) { return .regular }
        return ctx.rays[d] != nil || ctx.roles[d] != nil || ctx.bold & Mask.bit(d) != 0 ? .heavy : .medium
    }

    /// A note's color, or two when it's in two of a hint's patterns.
    func noteColors(_ d: Int) -> [Color] {
        let bit = Mask.bit(d)
        if (ctx.eliminated | ctx.clashing) & bit != 0 { return [.red] }
        if ctx.missing & bit != 0 { return [.green] }
        // The cause of the guide's rays, in their colors.
        if let colors = ctx.rays[d] { return colors }
        if isGhost(d) { return [.secondary.opacity(0.55)] }
        if ctx.roles[d] != nil { return [.primary] }
        return [ctx.bold & bit != 0 ? theme.accent : .secondary]
    }

    func noteBackground(_ d: Int) -> AnyShapeStyle {
        noteBox(d).map { AnyShapeStyle(Self.split($0.colors).opacity($0.alpha)) } ?? AnyShapeStyle(.clear)
    }

    /// The tint behind a note, and how strong: a hint's role, a ray's cause (the tints of two), a ghost.
    func noteBox(_ d: Int) -> (colors: [Color], alpha: Double)? {
        if let role = ctx.roles[d] { return ([role.color], 0.45) }
        if let colors = ctx.rays[d] { return (colors, 0.2) }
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
