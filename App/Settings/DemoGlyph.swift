import SwiftUI

/// The text the looping demos draw (`SmartEntryDemoView`, `DragNotesDemoView`), as Canvas symbols:
/// SwiftUI lays each out once, where drawing `Text` in the canvas laid every digit out again on every
/// frame. They're laid out for a cell of `referenceCell` points and scaled to the real cell as drawn.
enum DemoGlyph: Hashable {
    case given(Int), note(Int), armedNote(Int), entry(Int), key(Int), armedKey(Int), notesPad

    static let referenceCell: CGFloat = 48

    /// Every glyph, tagged, for `Canvas`'s `symbols`. Sizes are fractions of a cell, as on the board.
    @ViewBuilder static func symbols(accent: Color) -> some View {
        let size = { (f: Double) in referenceCell * f }
        ForEach(1...9, id: \.self) { d in
            let digit = Text(verbatim: "\(d)")
            digit.font(.system(size: size(0.62), weight: .semibold, design: .rounded)).foregroundStyle(.primary).tag(given(d))
            digit.font(.system(size: size(0.27))).foregroundStyle(.secondary).tag(note(d))
            digit.font(.system(size: size(0.27), weight: .bold)).foregroundStyle(accent).tag(armedNote(d))
            digit.font(.system(size: size(0.62), design: .rounded)).foregroundStyle(accent).tag(entry(d))
            digit.font(.system(size: size(0.3), weight: .semibold)).foregroundStyle(.primary).tag(key(d))
            digit.font(.system(size: size(0.3), weight: .semibold)).foregroundStyle(.white).tag(armedKey(d))
        }
        Text("Notes pad").font(.system(size: size(0.26), weight: .medium)).foregroundStyle(.secondary).tag(notesPad)
    }
}

extension GraphicsContext {
    /// Draws a demo glyph for cells of side `cell`, with its anchor on `point`, scaled by `scale`.
    func draw(_ glyph: DemoGlyph, cell: CGFloat, at point: CGPoint, scale: Double = 1, anchor: UnitPoint = .center) {
        guard let s = resolveSymbol(id: glyph) else { return }
        let f = scale * cell / DemoGlyph.referenceCell
        let w = s.size.width * f, h = s.size.height * f
        draw(s, in: CGRect(x: point.x - w * anchor.x, y: point.y - h * anchor.y, width: w, height: h))
    }
}
