import SwiftUI

/// Behind a page of glass: a soft wash of color, fading down the page, for the glass to catch and
/// bend. Dark mode washes the accent over black; light mode runs the app icon's gradient the way the
/// icon does, light cyan at the top through its middle blue to its deep blue.
struct GlassBackground: View {
    @Environment(\.colorScheme) private var colorScheme

    // The app icon's background gradient (App/AppIcon.icon): top, middle and bottom.
    private static let iconLight = Color(red: 99 / 255, green: 233 / 255, blue: 255 / 255)
    private static let iconMiddle = Color(red: 50 / 255, green: 179 / 255, blue: 212 / 255)
    private static let iconDeep = Color(red: 0 / 255, green: 124 / 255, blue: 169 / 255)

    var body: some View {
        LinearGradient(colors: colors, startPoint: .top, endPoint: .bottom)
            .ignoresSafeArea()
    }

    private var colors: [Color] {
        colorScheme == .dark
            ? [Color.accentColor.opacity(0.22), Color.accentColor.opacity(0.06), .clear]
            : [Self.iconLight.opacity(0.75), Self.iconMiddle.opacity(0.45), Self.iconDeep.opacity(0.30)]
    }
}
