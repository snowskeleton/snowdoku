import SwiftUI

/// The one-pad layout's slim row above the pad: the highlighter and the game menu.
struct OnePadToolbar: View {
    @Bindable var game: Game

    var body: some View {
        HStack(spacing: 4) {
            Spacer()
            HighlightKey(game: game) { on, toggle in
                Button(action: toggle) {
                    Image(systemName: "highlighter")
                        .foregroundStyle(on ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.primary))
                        .frame(width: 44, height: 36)
                        .background(on ? Color.accentColor.opacity(0.15) : .clear, in: .capsule)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Highlight")
            }
            GameMenu(game: game) {
                Image(systemName: "ellipsis.circle")
                    .frame(width: 44, height: 36)
                    .contentShape(.rect)
            }
            .foregroundStyle(.primary)
        }
        .font(.title3)
        .disabled(game.isComplete)
    }
}
