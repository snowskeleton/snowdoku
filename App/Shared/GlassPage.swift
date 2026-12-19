import SwiftUI

/// A scrolling page of glass tiles or sections over the accent wash, no wider than reads well.
struct GlassPage<Content: View>: View {
    var spacing = 12.0
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: spacing) { content }
                .glassGroup()
                .padding()
                .frame(maxWidth: 640)
                .frame(maxWidth: .infinity)
        }
        .background { GlassBackground() }
    }
}
