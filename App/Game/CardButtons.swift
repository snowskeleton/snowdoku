import SwiftUI

/// A floating card's buttons: in one row, the last ones at the far end, or stacked one per line
/// when the row doesn't fit (at large text sizes), so no label ever wraps inside its button.
struct CardButtons<Leading: View, Trailing: View>: View {
    @ViewBuilder var leading: Leading
    @ViewBuilder var trailing: Trailing

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack {
                leading.fixedSize()
                Spacer()
                trailing.fixedSize()
            }
            // Then the leading buttons as their icons (Learn's book), if that's enough.
            HStack {
                leading.labelStyle(.iconOnly).fixedSize()
                Spacer()
                trailing.fixedSize()
            }
            VStack(alignment: .leading) {
                leading
                trailing
            }
            .lineLimit(1)
            .minimumScaleFactor(0.6)
        }
    }
}
