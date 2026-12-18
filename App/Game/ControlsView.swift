import SwiftUI
import SudokuCore

/// The two-pad layout's controls row: Undo, Redo, Erase, the highlighter, Hint and the game menu.
struct ControlsView: View {
    @Bindable var game: Game

    var body: some View {
        HStack {
            Button("Undo", systemImage: "arrow.uturn.backward", action: game.undo)
                .disabled(!game.canUndo)
            Button("Redo", systemImage: "arrow.uturn.forward", action: game.redo)
                .disabled(!game.canRedo)
            Button("Erase", systemImage: "eraser", action: game.erase)
            HighlightKey(game: game) { on, toggle in
                Button(action: toggle) {
                    // Inside the label: the button style's own color would cover one set outside.
                    Label("Highlight", systemImage: "highlighter")
                        .foregroundStyle(on ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.primary))
                }
            }
            Button("Hint", systemImage: "lightbulb", action: showHint)
                .disabled(game.guided)
            GameMenu(game: game) {
                Label("More", systemImage: "ellipsis.circle")
                    .labelStyle(VerticalLabelStyle())
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .contentShape(.rect)
            }
            .foregroundStyle(.primary)
        }
        .labelStyle(VerticalLabelStyle())
        .buttonStyle(ControlButtonStyle())
        .disabled(game.isComplete)
    }

    func showHint() {
        withAnimation { game.requestHint() }
    }
}
