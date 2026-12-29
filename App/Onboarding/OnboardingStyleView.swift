import SwiftUI

/// The introduction's last page, whatever the player knows: the play style presets, each with the same
/// tap acted out its way. Smart, the default, comes first and chosen (or the player's own, when they
/// see this again).
struct OnboardingStyleView: View {
    let back: () -> Void
    /// Called with the style picked, nil to leave a player's own mix of settings alone.
    let finish: (PlayStyle?) -> Void
    @State private var picked = PlayStyle.current()

    var body: some View {
        OnboardingPage(title: "Play style", button: "Start Playing", back: back) { finish(picked) } content: {
            ForEach(PlayStyle.allCases.reversed()) { style in
                Button { picked = style } label: { card(style) }
                    .buttonStyle(GlassTileStyle())
                    .overlay {
                        if picked == style {
                            RoundedRectangle(cornerRadius: GlassTileStyle.radius).strokeBorder(.tint, lineWidth: 3)
                        }
                    }
                    .accessibilityAddTraits(picked == style ? .isSelected : [])
                    .accessibilityIdentifier("playStyle.\(style.rawValue)")
            }
            Text("Change it any time in Settings.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
        }
    }

    func card(_ style: PlayStyle) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                TileLabel(title: style.label, subtitle: style.summary)
                Image(systemName: picked == style ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(picked == style ? AnyShapeStyle(.tint) : AnyShapeStyle(.tertiary))
            }
            SmartEntryDemoView(demo: style.demo)
        }
    }
}
