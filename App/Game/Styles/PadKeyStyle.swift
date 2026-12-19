import SwiftUI

/// A digit pad key: a pane of glass (tinted when armed) that reacts to the touch, or system fills
/// before Liquid Glass. Either way pressed, disabled and dark mode come for free.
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
    @ViewBuilder func padKeyBackground(armed: Bool = false, pressed: Bool = false) -> some View {
        if #available(iOS 26, macOS 26, *) {
            glassEffect(armed ? .regular.tint(.accentColor).interactive() : .regular.interactive(),
                        in: .rect(cornerRadius: 12))
        } else {
            background(armed ? AnyShapeStyle(Color.accentColor) : pressed ? AnyShapeStyle(.fill.secondary) : AnyShapeStyle(.fill.tertiary),
                       in: .rect(cornerRadius: 10))
        }
    }

    /// An icon button in the bar over the keys: a small glass capsule, tinted while it's on.
    @ViewBuilder func barButtonBackground(on: Bool) -> some View {
        if #available(iOS 26, macOS 26, *) {
            glassEffect(on ? .regular.tint(.accentColor.opacity(0.35)).interactive() : .regular.interactive(), in: .capsule)
        } else {
            background(on ? Color.accentColor.opacity(0.15) : .clear, in: .capsule)
        }
    }
}
