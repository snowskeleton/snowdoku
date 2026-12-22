import SwiftUI
import SudokuCore

struct DigitKey: View {
    @Bindable var game: Game
    let digit: Int
    /// What the key enters (`EntryInterpreter.mode(for:in:)`, worked out by the pad).
    let mode: EntryMode
    let height: Double
    /// A notes key drawn as a big digit: the Smart Entry pad, whose notes become digits when earned.
    var drawnBig = false
    /// When a hold entered the digit, so the tap the same touch ends with is skipped. A time, not
    /// a flag, so a touch that slid off the key (no tap) can't swallow a later tap.
    @State private var heldAt: Date?
    @AppStorage(GlassHighlights.key) private var glass = true
    /// The count of this digit still to place, under every big digit (Settings → Appearance).
    @AppStorage("digitCounts") private var showsCounts = true
    @ScaledMetric(relativeTo: .title) private var digitSize = 28.0
    @ScaledMetric(relativeTo: .body) private var noteSize = 15.0
    @ScaledMetric(relativeTo: .caption2) private var countSize = 11.0

    /// Enters notes rather than values.
    var small: Bool { mode.isNote }
    /// For a notes key: how its notes are drawn. A centered or Auto key's digit sits in the middle.
    var noteKind: NoteKind { mode.noteKind ?? .grid }

    var body: some View {
        let left = game.remaining(digit)
        let armed = game.armed == ArmedDigit(digit: digit, mode: mode)
        Button {
            if let h = heldAt, Date.now.timeIntervalSince(h) < 10 { heldAt = nil; return }
            heldAt = nil
            game.tapDigit(digit, mode: mode)
        } label: {
            ZStack(alignment: looksSmall ? notePosition : .center) {
                Color.clear
                if looksSmall {
                    Text("\(digit)")
                        .font(.system(size: min(noteSize, height * 0.4), weight: .semibold, design: .rounded))
                        .padding(.horizontal, 8).padding(.vertical, 5)
                } else {
                    // Grows with the text size, up to what the key holds; the key itself never grows.
                    VStack(spacing: 0) {
                        Text("\(digit)").font(.system(size: min(digitSize, height * (counts ? 0.62 : 0.78)), weight: .medium, design: .rounded))
                        if counts { Text("\(left)").font(.system(size: min(countSize, height * 0.22))).foregroundStyle(.secondary) }
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                }
            }
            .frame(maxWidth: .infinity, minHeight: height * PanelArrangement.minimumKeyScale, maxHeight: height)
        }
        // The highlighted digit's key wears the board's glass too (`GlassHighlights`).
        .buttonStyle(PadKeyStyle(armed: armed, small: looksSmall, finished: left == 0,
                                 glass: glass && GlassHighlights.isAvailable,
                                 lit: glass && GlassHighlights.isAvailable && BoardContext.highlightDigit(of: game) == digit))
        // The smart pad: holding the key with a cell selected enters the digit there as a digit,
        // whatever Smart Entry would make of a tap (`Game.holdKey`). (A simultaneous gesture:
        // `onLongPressGesture` on a Button never fires.)
        .simultaneousGesture(LongPressGesture(minimumDuration: 0.4).onEnded { _ in
            if drawnBig && game.holdKey(digit) { heldAt = .now }
        }, including: drawnBig ? .all : .subviews)
        .accessibilityAction(named: "Enter as digit") { if drawnBig { game.holdKey(digit) } }
        .accessibilityLabel(looksSmall ? "\(noteKind == .center ? "Center note" : "Note") \(digit)" : "\(digit), \(left) remaining")
        .accessibilityValue(left == 0 ? "finished" : "")
        .accessibilityAddTraits(armed ? .isSelected : [])
    }

    var looksSmall: Bool { small && !drawnBig }

    /// Shows how many of the digit are left to place. Small (notes) keys never do.
    var counts: Bool { showsCounts && !looksSmall && game.remaining(digit) > 0 }

    /// Small digits sit where they'd appear in a cell's notes.
    var notePosition: Alignment {
        // Auto notes are shown with the centered look too (`NoteNotation.auto`).
        if noteKind != .grid { return .center }
        let i = digit - 1
        let h: [HorizontalAlignment] = [.leading, .center, .trailing]
        let v: [VerticalAlignment] = [.top, .center, .bottom]
        return Alignment(horizontal: h[i % 3], vertical: v[i / 3])
    }
}
