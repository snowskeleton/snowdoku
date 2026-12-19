import SwiftUI

/// Liquid Glass where the system has it (iOS and macOS 26 and later), and the look it replaced
/// (materials and bordered buttons) before that.
extension View {
    /// A card floating over the game or the page: glass, or a material with a hairline and a shadow.
    @ViewBuilder func glassCard(cornerRadius: Double = 24) -> some View {
        if #available(iOS 26, macOS 26, *) {
            glassEffect(.regular, in: .rect(cornerRadius: cornerRadius))
        } else {
            background {
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(.regularMaterial)
                    .strokeBorder(Color.primary.opacity(0.08))
            }
            .shadow(color: .black.opacity(0.18), radius: 12, y: 4)
        }
    }

    /// A secondary button: glass, or bordered.
    @ViewBuilder func glassButton() -> some View {
        if #available(iOS 26, macOS 26, *) {
            buttonStyle(.glass)
        } else {
            buttonStyle(.bordered)
        }
    }

    /// The main button of a card or page: tinted glass, or bordered prominent.
    @ViewBuilder func glassProminentButton() -> some View {
        if #available(iOS 26, macOS 26, *) {
            buttonStyle(.glassProminent)
        } else {
            buttonStyle(.borderedProminent)
        }
    }

    /// Glass shapes near each other blend and morph as they come and go.
    @ViewBuilder func glassGroup(spacing: CGFloat? = nil) -> some View {
        if #available(iOS 26, macOS 26, *) {
            GlassEffectContainer(spacing: spacing) { self }
        } else {
            self
        }
    }

    #if os(iOS)
    /// The tab bar shrinks to its selected tab while a page scrolls down, as in the system apps.
    @ViewBuilder func tabBarMinimizesOnScroll() -> some View {
        if #available(iOS 26, *) {
            tabBarMinimizeBehavior(.onScrollDown)
        } else {
            self
        }
    }
    #endif
}
