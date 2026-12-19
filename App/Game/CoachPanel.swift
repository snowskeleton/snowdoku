import SwiftUI
import SudokuCore

/// Floats over the controls during a spotlight question or tutorial: what it practices, or why the
/// last move wasn't the answer. Like the hint panel, it never moves the board. It sits above the
/// keys (they stay usable), so it covers the bottom of the board; past `maxHeight` it scrolls
/// rather than covering more.
struct CoachPanel: View {
    let game: Game
    static let maxHeight = 140.0

    var body: some View {
        if let coach = game.coach {
            HStack(alignment: .top) {
                icon(coach)
                FitsOrScrolls {
                    Text(coach.text)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityIdentifier("coachText")
                }
                Spacer(minLength: 0)
                Button("Close", systemImage: "xmark", action: close)
                    .labelStyle(.iconOnly)
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(.rect)
                    .padding(-12)
            }
            .padding()
            .frame(maxWidth: .infinity, maxHeight: Self.maxHeight, alignment: .topLeading)
            .fixedSize(horizontal: false, vertical: true)
            .background {
                RoundedRectangle(cornerRadius: 16)
                    .fill(.regularMaterial)
                    .strokeBorder(Color.primary.opacity(0.08))
            }
            .shadow(color: .black.opacity(0.18), radius: 12, y: 4)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("coachPanel")
            // A card has the controls' height at most; past this size it would show only a line or two.
            .dynamicTypeSize(...DynamicTypeSize.accessibility2)
            .id(game.attempts) // a new bounce replaces the card visibly, even with the same text
        }
    }

    @ViewBuilder func icon(_ c: Coach) -> some View {
        switch c {
        case .intro:
            Image(systemName: "graduationcap.fill").foregroundStyle(Color.accentColor)
        case .feedback(.conflict, _), .feedback(.wrong, _):
            Image(systemName: "xmark.circle.fill").foregroundStyle(.red)
        case .feedback:
            Image(systemName: "checkmark.circle").foregroundStyle(.orange)
        }
    }

    func close() { withAnimation { game.coach = nil } }
}
