import SwiftUI

/// Home's rows: icon beside the text, or above it at the accessibility text sizes, where beside it
/// leaves the words too little room ("Lesso / ns").
struct HomeRowLabelStyle: LabelStyle {
    @Environment(\.dynamicTypeSize) private var typeSize

    func makeBody(configuration: Configuration) -> some View {
        if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 6) {
                configuration.icon
                configuration.title
            }
        } else {
            Label(configuration)
        }
    }
}
