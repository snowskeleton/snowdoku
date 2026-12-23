import SwiftUI

/// A digit pad key, faced like the board (`PadKeyFace`): accent when armed, darker while pressed.
/// On iOS / macOS 26, the highlighted digit's key is lit instead: the board's glass bubble pops in
/// under it and its digit grows in the accent color, as the digit's cells do on the board.
struct PadKeyStyle: ButtonStyle {
    @Environment(\.theme) private var theme
    var armed: Bool
    var small: Bool
    /// All nine of this digit are placed. Notes keys show it too, so it stays visible in Notes mode.
    var finished: Bool
    /// Glass highlights are on (Settings → Appearance → Glass): an armed key is lit, not filled.
    var glass = false
    /// The board highlights this key's digit, and draws it under glass (`GlassHighlights`).
    var lit = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(foreground)
            // Only the size springs; the color changes at once, as on the board.
            .transaction { $0.animation = nil }
            .scaleEffect(lit ? 1.15 : 1)
            // With Reduce Motion the digit doesn't spring, and the glass only fades.
            .transaction { if reduceMotion { $0.animation = nil } }
            // The glass is the label's own, so the digit sits on it: the panel is a glass container,
            // which draws any other glass over the views in it.
            .modifier(PadKeyGlass(lit: lit, armed: armed))
            // It bounces only on the way in: bouncing on the way out, the glass overshoots past
            // nothing and pops back as a speck in the key's centre before it settles.
            .animation(reduceMotion ? .easeInOut(duration: 0.2) : lit ? .spring(duration: 0.4, bounce: 0.4) : .smooth(duration: 0.3), value: lit)
        .padKeyBackground(armed: armed && !glass, pressed: configuration.isPressed)
        .contentShape(.rect)
    }

    var foreground: AnyShapeStyle {
        if lit { AnyShapeStyle(theme.accent) }
        else if armed { AnyShapeStyle(.white) }
        else if finished { small ? AnyShapeStyle(.quaternary) : AnyShapeStyle(.tertiary) }
        else if small { AnyShapeStyle(.secondary) }
        else { AnyShapeStyle(.primary) }
    }
}

extension View {
    /// A pad key's face, for keys that aren't buttons with `PadKeyStyle` (the menu key).
    func padKeyBackground(armed: Bool = false, pressed: Bool = false) -> some View {
        modifier(PadKeyFace(armed: armed, pressed: pressed))
    }

    /// An icon button in the bar over the keys: a small capsule faced like the keys, tinted while it's on.
    func barButtonBackground(on: Bool) -> some View {
        modifier(BarButtonFace(on: on))
    }
}
