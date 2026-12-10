import SwiftUI

/// The highlighter: turns highlighting on with the color used last, or off. While it's on, the
/// palette covers the pads (`HighlightPalette`) and board taps paint cells.
struct HighlightKey<Key: View>: View {
    @Bindable var game: Game
    @ViewBuilder let key: (_ on: Bool, _ toggle: @escaping () -> Void) -> Key
    @AppStorage("highlightColor") private var lastColor = Int(HighlightColor.yellow.rawValue)

    var body: some View {
        key(game.highlighting != nil, toggle)
            .accessibilityAddTraits(game.highlighting != nil ? .isSelected : [])
    }

    func toggle() {
        game.highlighting = game.highlighting == nil
            ? .color(HighlightColor(rawValue: UInt8(lastColor)) ?? .yellow)
            : nil
    }
}
