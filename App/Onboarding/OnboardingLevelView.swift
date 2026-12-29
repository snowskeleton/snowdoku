import SwiftUI

/// The first question: how much sudoku the player knows.
struct OnboardingLevelView: View {
    let choose: (OnboardingLevel) -> Void

    var body: some View {
        GeometryReader { geo in
            ScrollView {
                VStack(spacing: 12) {
                    Text("Snowdoku")
                        .font(.largeTitle.bold())
                        .accessibilityAddTraits(.isHeader)
                        .padding(.bottom, 24)
                    ForEach(OnboardingLevel.allCases) { level in
                        Button { choose(level) } label: { TileLabel(title: level.label, chevron: true) }
                            .accessibilityIdentifier("onboarding.\(level.rawValue)")
                    }
                }
                .buttonStyle(GlassTileStyle())
                .padding()
                .frame(maxWidth: 520)
                .frame(maxWidth: .infinity, minHeight: geo.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }
}
