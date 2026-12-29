import SwiftUI

/// A page of the introduction without a board: a title, its content, and the button that goes on,
/// always in reach at the bottom.
struct OnboardingPage<Content: View>: View {
    let title: String
    let button: String
    let back: () -> Void
    let action: () -> Void
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(title)
                    .font(.largeTitle.bold())
                    .accessibilityAddTraits(.isHeader)
                content
            }
            .padding()
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            HStack { OnboardingBackButton(action: back); Spacer() }
                .padding(.horizontal)
        }
        .safeAreaInset(edge: .bottom) {
            Button(action: action) {
                Text(button)
                    .font(.headline)
                    .frame(maxWidth: 320)
                    .padding(.vertical, 4)
            }
            .glassProminentButton()
            .controlSize(.large)
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .keyboardShortcut(.defaultAction)
            .padding()
            .accessibilityIdentifier("onboardingNext")
        }
    }
}
