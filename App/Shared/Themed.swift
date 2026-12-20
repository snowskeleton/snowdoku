import SwiftUI

/// Puts the picked colors (`Theme`) into the environment, for light or dark mode as this view is
/// drawn, and tints the system's controls with its accent.
struct Themed: ViewModifier {
    @AppStorage(Theme.key) private var hex = ""
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        let theme = Theme(hex: hex, dark: colorScheme == .dark)
        content
            .tint(theme.accent)
            .environment(\.theme, theme)
    }
}

extension View {
    func themed() -> some View { modifier(Themed()) }
}
