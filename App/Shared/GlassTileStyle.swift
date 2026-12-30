import SwiftUI

/// Tiles (Home, Open Play): full-width panes of glass that react to the touch. The prominent one (Continue)
/// is tinted with the accent color. Before Liquid Glass, rounded cards like a grouped list's.
struct GlassTileStyle: ButtonStyle {
    var prominent = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(prominent ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
            .tint(prominent ? .white : nil)
            .padding(.horizontal, 18)
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
            .modifier(Face(prominent: prominent, pressed: configuration.isPressed))
            .contentShape(.rect(cornerRadius: Self.radius))
    }

    static let radius = 26.0

    private struct Face: ViewModifier {
        @Environment(\.theme) private var theme
        let prominent: Bool
        let pressed: Bool

        func body(content: Content) -> some View {
            if #available(iOS 26, macOS 26, *) {
                content.glassEffect(prominent ? .regular.tint(theme.accent).interactive() : .regular.interactive(),
                                    in: .rect(cornerRadius: GlassTileStyle.radius))
            } else {
                content
                    .background(prominent ? AnyShapeStyle(theme.accent) : AnyShapeStyle(.background.secondary),
                                in: .rect(cornerRadius: GlassTileStyle.radius))
                    .opacity(pressed ? 0.7 : 1)
            }
        }
    }
}
