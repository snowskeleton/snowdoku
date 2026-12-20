import SwiftUI

/// Behind the game screen: the app icon's colors radiating out from the board, deep blue at its edge
/// to light cyan at the screen's corners (in dark mode, a glow of the middle blue fading to black).
struct GameBackground: View {
    let board: Anchor<CGRect>?
    @Environment(\.colorScheme) private var colorScheme

    private static let iconLight = Color(red: 99 / 255, green: 233 / 255, blue: 255 / 255)
    private static let iconMiddle = Color(red: 50 / 255, green: 179 / 255, blue: 212 / 255)
    private static let iconDeep = Color(red: 0 / 255, green: 124 / 255, blue: 169 / 255)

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
            return [Self.iconMiddle.opacity(0.35), Self.iconMiddle.opacity(0.10), .clear]
        }
        return [Self.iconDeep.opacity(0.55), Self.iconMiddle.opacity(0.30), Self.iconLight.opacity(0.10)]
    }
}
