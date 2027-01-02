import SwiftUI
import SudokuCore

/// Draws one control panel item, as a pad key or as an icon in the bar. The only part of the
/// panel that knows what a key does.
struct PanelItemView: View {
    @Environment(\.theme) private var theme
    enum Look {
        /// A pad key of this height.
        case key(height: Double)
        /// An icon in the bar above the keys.
        case bar
        /// A button in the navigation bar (`panelBarInToolbar`).
        case toolbar
    }

    @Bindable var game: Game
    let item: PanelItem
    let look: Look
    /// What the keys enter (`EntryInterpreter`), from the panel's settings, so keys redraw when one changes.
    let context: EntryInterpreter.Context
    @ScaledMetric(relativeTo: .title2) private var iconSize = 22.0

    var body: some View {
        switch item {
        case .digit(let d):
            DigitKey(game: game, digit: d, mode: EntryInterpreter.mode(for: .mainPad, in: context), height: height,
                     drawnBig: context.style == .smart)
        case .note(let d):
            DigitKey(game: game, digit: d, mode: EntryInterpreter.mode(for: .notesPad, in: context), height: height)
        case .mode(let m):
            ModeKey(title: m.title(context.notation), mode: m, on: game.padMode.shown(context.notation) == m, height: height) {
                game.choosePadMode(m)
            }
        case .undo:
            action("Undo", "arrow.uturn.backward", action: game.undo).disabled(!game.canUndo || game.focus != nil)
        case .redo:
            action("Redo", "arrow.uturn.forward", action: game.redo).disabled(!game.canRedo)
        case .hint:
            action("Hint", "lightbulb") { withAnimation { game.requestHint() } }
                // A hint can take a moment to work out on the hardest puzzles.
                .symbolEffect(.pulse, isActive: game.isPlanning && !game.guided)
                // The guide shows every move; a hint would only talk over it.
                .disabled(game.guided || game.focus != nil)
        case .highlight:
            HighlightKey(game: game) { on, toggle in action("Highlight", "highlighter", on: on, action: toggle) }
        case .menu:
            GameMenu(game: game) { menuLabel }.foregroundStyle(.primary)
        }
    }

    var height: Double {
        if case .key(let h) = look { h } else { 36 }
    }

    @ViewBuilder func action(_ title: String, _ systemImage: String, on: Bool = false, action: @escaping () -> Void) -> some View {
        switch look {
        case .key(let height):
            ActionKey(title: title, systemImage: systemImage, height: height, on: on, action: action)
        case .bar:
            Button(action: action) {
                Image(systemName: systemImage)
                    // Inside the label: the button style's own color would cover one set outside.
                    .foregroundStyle(on ? AnyShapeStyle(theme.accent) : AnyShapeStyle(.primary))
                    .frame(width: 44, height: 36)
                    .barButtonBackground(on: on)
            }
            .buttonStyle(BarButtonStyle())
            .accessibilityLabel(title)
        case .toolbar:
            Button(title, systemImage: systemImage, action: action)
                .tint(on ? theme.accent : nil)
        }
    }

    @ViewBuilder var menuLabel: some View {
        switch look {
        case .key(let height):
            Image(systemName: "ellipsis.circle")
                .font(.system(size: min(iconSize, height * 0.5)))
                .frame(maxWidth: .infinity, minHeight: height * PanelArrangement.minimumKeyScale, maxHeight: height)
                .padKeyBackground()
                .contentShape(.rect)
        case .toolbar:
            Label("Menu", systemImage: "ellipsis")
        case .bar:
            Image(systemName: "ellipsis")
                .frame(width: 44, height: 36)
                .barButtonBackground(on: false)
                .contentShape(.rect)
        }
    }
}
