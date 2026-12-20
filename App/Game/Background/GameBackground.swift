import SwiftUI

/// Behind the game screen: the theme's colors (`Theme`, the app icon's unless the player picked
/// another) radiating out from the board, the deep color at its edge to the light one at the screen's
/// corners (in dark mode, a glow of the middle color fading to black).
struct GameBackground: View {
    let board: Anchor<CGRect>?
    @Environment(\.colorScheme) private var colorScheme

    @Environment(\.theme) private var theme

    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            let rect = board.map { geo[$0] } ?? CGRect(x: size.width / 2, y: size.height / 2, width: 0, height: 0)
            let center = CGPoint(x: rect.midX, y: rect.midY)
            // Out to the farthest corner of the screen.
            let far = [CGPoint.zero, CGPoint(x: size.width, y: 0), CGPoint(x: 0, y: size.height), CGPoint(x: size.width, y: size.height)]
                .map { hypot($0.x - center.x, $0.y - center.y) }.max() ?? 1
            RadialGradient(colors: colors,
                           center: UnitPoint(x: size.width > 0 ? center.x / size.width : 0.5, y: size.height > 0 ? center.y / size.height : 0.5),
                           startRadius: rect.width / 2, endRadius: max(far, rect.width / 2 + 1))
        }
        .ignoresSafeArea()
    }

    private var colors: [Color] {
        if colorScheme == .dark {
            return [theme.middle.opacity(0.35), theme.middle.opacity(0.10), .clear]
        }
        return [theme.deep.opacity(0.55), theme.middle.opacity(0.30), theme.light.opacity(0.10)]
    }
}
