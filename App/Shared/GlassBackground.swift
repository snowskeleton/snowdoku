import SwiftUI

/// Behind a page of glass: a soft wash of color, fading down the page, for the glass to catch and
/// bend. Dark mode washes the accent over black; light mode runs the theme's gradient (`Theme`) the
/// way the app icon does, its light color at the top through the middle to the deep one.
struct GlassBackground: View {
    @Environment(\.colorScheme) private var colorScheme

    @Environment(\.theme) private var theme

    var body: some View {
        LinearGradient(colors: colors, startPoint: .top, endPoint: .bottom)
            .ignoresSafeArea()
    }

    private var colors: [Color] {
        colorScheme == .dark
            ? [theme.accent.opacity(0.22), theme.accent.opacity(0.06), .clear]
            : [theme.light.opacity(0.75), theme.middle.opacity(0.45), theme.deep.opacity(0.30)]
    }
}
