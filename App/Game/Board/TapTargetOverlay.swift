#if DEBUG
import SwiftUI

/// DEBUG only (`-showTapTargets YES`): tints the board by where a touch at each point would go, so
/// the adaptive hit regions (`TapTargeting`) can be judged by eye. Four colors, so no two touching
/// cells share one; where a region spills over a grid line, the line no longer matches the colors.
struct TapTargetOverlay: View {
    let cell: CGFloat
    let target: (CGPoint) -> Int

    private static let colors: [Color] = [.red, .blue, .green, .orange]

    var body: some View {
        Canvas { ctx, size in
            let step: CGFloat = 3
            var y: CGFloat = 0
            while y < size.height {
                var x: CGFloat = 0
                while x < size.width {
                    let c = target(CGPoint(x: x + step / 2, y: y + step / 2))
                    let color = Self.colors[(c / 9 % 2) * 2 + c % 9 % 2]
                    ctx.fill(Path(CGRect(x: x, y: y, width: step, height: step)), with: .color(color.opacity(0.28)))
                    x += step
                }
                y += step
            }
        }
        .frame(width: cell * 9, height: cell * 9)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
#endif
