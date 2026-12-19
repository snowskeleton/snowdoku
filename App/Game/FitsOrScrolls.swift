import SwiftUI

/// Its content as it is, or scrolling when the floating card it's in has reached its tallest
/// (at large text sizes, a long hint), so a card never grows over the board or off the screen.
struct FitsOrScrolls<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        ViewThatFits(in: .vertical) {
            content
            // Flashes its scroll bar, so a cut-off line reads as "there's more".
            ScrollView { content }
                .scrollIndicatorsFlash(onAppear: true)
        }
    }
}
