import SwiftUI

/// A button or link in a glass section: a full-width row that dims while pressed, with a chevron
/// when it opens a page.
struct GlassRowStyle: ButtonStyle {
    var chevron = false

    func makeBody(configuration: Configuration) -> some View {
        HStack {
            configuration.label
                .frame(maxWidth: .infinity, alignment: .leading)
            if chevron {
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
        }
        .foregroundStyle(.primary)
        .glassRow()
        .contentShape(.rect)
        .background(configuration.isPressed ? AnyShapeStyle(.fill.tertiary) : AnyShapeStyle(.clear))
    }
}
