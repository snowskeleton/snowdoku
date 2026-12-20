import SwiftUI

/// The board's glass bubble on the highlighted digit's pad key (iOS / macOS 26), with the same tint
/// as the digit's cells (`GlassHighlights`); a little stronger while the digit is armed. Applied to
/// the key's label, which then sits on it.
struct PadKeyGlass: ViewModifier {
    @Environment(\.theme) private var theme
    var lit: Bool
    var armed: Bool
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        if #available(iOS 26, macOS 26, *) {
            let t = CellTint(colorScheme: colorScheme, contrast: contrast)
            let glass: Glass = lit
                ? .regular.tint(theme.accent.opacity((armed ? t.selected : t.sameDigit) * GlassHighlights.tintShare))
                : .identity
            // Inset a little from the key's edge, like the board's glass from the grid.
            content
                .padding(-2)
                .glassEffect(glass, in: .rect(cornerRadius: 10, style: .continuous))
                .padding(2)
        } else {
            content
        }
    }
}
