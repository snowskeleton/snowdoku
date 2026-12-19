import SwiftUI

/// A list section as one pane of glass: a header, its rows with hairlines between them, and a
/// footer. Buttons and links in it are rows (`GlassRowStyle`); anything else takes `glassRow()`.
struct GlassSection<Content: View>: View {
    var title: String?
    var footer: String?
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let title {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 16)
                    .accessibilityAddTraits(.isHeader)
            }
            VStack(spacing: 0) {
                Group(subviews: content) { rows in
                    ForEach(rows) { row in
                        row
                        if row.id != rows.last?.id { Divider().padding(.leading, 16) }
                    }
                }
            }
            .buttonStyle(GlassRowStyle())
            .clipShape(.rect(cornerRadius: GlassSection.radius))
            .glassPanel(cornerRadius: GlassSection.radius)
            if let footer {
                Text(footer)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 16)
            }
        }
    }
}

extension GlassSection {
    static var radius: Double { 26 }
}

extension View {
    /// A row of a glass section that isn't a button: the rows' padding.
    func glassRow() -> some View {
        padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// A pane of glass a page's content sits on: glass, or the grouped list's card before it.
    @ViewBuilder func glassPanel(cornerRadius: Double = 26) -> some View {
        if #available(iOS 26, macOS 26, *) {
            glassEffect(.regular, in: .rect(cornerRadius: cornerRadius))
        } else {
            background(.background.secondary, in: .rect(cornerRadius: cornerRadius))
        }
    }
}
