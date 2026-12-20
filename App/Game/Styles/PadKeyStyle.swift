import SwiftUI

/// A digit pad key, faced like the board (`PadKeyFace`): accent when armed, darker while pressed.
struct PadKeyStyle: ButtonStyle {
    var armed: Bool
    var small: Bool
    /// All nine of this digit are placed. Notes keys show it too, so it stays visible in Notes mode.
    var finished: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(foreground)
            .padKeyBackground(armed: armed, pressed: configuration.isPressed)
            .contentShape(.rect)
    }

    var foreground: AnyShapeStyle {
        if armed { AnyShapeStyle(.white) }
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
