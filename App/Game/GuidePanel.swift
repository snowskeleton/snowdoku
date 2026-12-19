import SwiftUI
import SudokuCore

/// Floats over the pads while guided mode is on: the move to make and why. The board shows where,
/// and a ghost finger shows how (`GuideFinger`). The guide arms the digits, so the card can cover
/// the pads; it carries Undo, puts itself away (the header's Guide button brings it back) for a move
/// of the player's own, and stops the guide. It's never taller than the controls and pads
/// (`maxHeight`): a long explanation scrolls instead of covering the board.
struct GuidePanel: View {
    let game: Game
    let maxHeight: Double

    var body: some View {
        if let m = game.guidedMove {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline) {
                    Image(systemName: "hand.point.up.left.fill")
                        .foregroundStyle(Color.accentColor)
                    Text(GuideInstruction.title(m))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 0)
                    controls
                }
                ViewThatFits(in: .vertical) {
                    words(m)
                    ScrollView { words(m) }
                }
            }
            .padding()
            .frame(maxWidth: .infinity, maxHeight: maxHeight > 0 ? maxHeight : nil, alignment: .topLeading)
            .fixedSize(horizontal: false, vertical: true)
            .background {
                RoundedRectangle(cornerRadius: 16)
                    .fill(.regularMaterial)
                    .strokeBorder(Color.primary.opacity(0.08))
            }
            .shadow(color: .black.opacity(0.18), radius: 12, y: 4)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("guidePanel")
            // A card has the controls' height at most; past this size it would show only a line or two.
            .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        }
    }

    func words(_ m: GuideMove) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(GuideInstruction.text(m, gestures: game.guidedGestures, hold: game.guidedHold))
                .font(.headline)
                .accessibilityIdentifier("guideInstruction")
            Text(m.text)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("guideText")
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    var controls: some View {
        HStack(spacing: 18) {
            Button("Undo", systemImage: "arrow.uturn.backward", action: game.undo)
                .disabled(!game.canUndo)
            Button("Hide guide", systemImage: "chevron.down") { withAnimation { game.guideCardHidden = true } }
            Button("Stop", systemImage: "xmark") { withAnimation { game.setGuided(false) } }
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.plain)
        .foregroundStyle(.secondary)
        .font(.body.weight(.medium))
    }
}
