import SwiftUI

/// A pad key's face: solid like the board (white, or black in dark mode), edged and shadowed so it
/// stands out from the colors behind the game, and filled with the accent while armed. (With glass
/// highlights on, an armed key isn't filled: it wears `PadKeyGlass` instead, from `PadKeyStyle`.)
struct PadKeyFace: ViewModifier {
    @Environment(\.theme) private var theme
    var armed: Bool
    var pressed: Bool
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 12)
        let dark = colorScheme == .dark
        let fill = armed ? theme.accent
            : pressed ? Color(white: dark ? 0.18 : 0.9) : Color(white: dark ? 0 : 1)
        content
            .background(fill, in: shape)
            .overlay(shape.strokeBorder(Color.primary.opacity(dark ? 0.25 : 0.12), lineWidth: 1))
            .shadow(color: .black.opacity(dark ? 0.5 : 0.15), radius: 3, y: 1.5)
    }
}
