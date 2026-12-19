import SwiftUI

/// Behind Home's glass: a soft wash of the accent color, fading down the page, for the glass to
/// catch and bend.
struct HomeBackground: View {
    var body: some View {
        LinearGradient(colors: [Color.accentColor.opacity(0.22), Color.accentColor.opacity(0.06), .clear],
                       startPoint: .top, endPoint: .bottom)
            .ignoresSafeArea()
    }
}
