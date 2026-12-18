import SwiftUI

/// A game action (Undo, Redo, Hint) drawn as a pad key, the size of a digit key.
struct ActionKey: View {
    let title: String
    let systemImage: String
    let height: Double
    /// A toggle that's on (the highlighter), drawn like a chosen key.
    var on = false
    let action: () -> Void
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.title2)
                .frame(maxWidth: .infinity, minHeight: height, maxHeight: height)
                .opacity(isEnabled ? 1 : 0.35)
        }
        .buttonStyle(PadKeyStyle(armed: on, small: false, finished: false))
        .accessibilityLabel(title)
    }
}
