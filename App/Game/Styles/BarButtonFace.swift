import SwiftUI

/// An icon button over the keys: a small capsule faced like the keys (`PadKeyFace`), tinted while it's on.
struct BarButtonFace: ViewModifier {
    @Environment(\.theme) private var theme
    var on: Bool
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        let dark = colorScheme == .dark
        content
            .background(Color(white: dark ? 0 : 1), in: .capsule)
            .background(on ? theme.accent.opacity(0.25) : .clear, in: .capsule)
            .overlay(Capsule().strokeBorder(on ? theme.accent.opacity(0.6) : Color.primary.opacity(dark ? 0.25 : 0.12), lineWidth: 1))
            .shadow(color: .black.opacity(dark ? 0.5 : 0.15), radius: 3, y: 1.5)
    }
}
