import SwiftUI

/// A tip over the bar above the keys, like the Finish pill, so it covers neither the board nor a key.
/// A tap puts it away.
struct TipCard: View {
    @Environment(\.theme) private var theme
    let text: String
    let close: () -> Void

    var body: some View {
        Button(action: close) {
            HStack(spacing: 10) {
                Image(systemName: "graduationcap.fill").foregroundStyle(theme.accent)
                Text(text)
                    .font(.subheadline.weight(.medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Image(systemName: "xmark").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
            }
            .padding(.horizontal, 14)
            .frame(height: 40)
            .glassCard(cornerRadius: 20)
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .accessibilityHint("Closes the tip")
        .accessibilityIdentifier("tipCard")
    }
}
