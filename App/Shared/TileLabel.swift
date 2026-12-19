import SwiftUI

/// What a glass tile or row says: an optional icon, the name, up to two lines under it, and a
/// chevron when it opens a page.
struct TileLabel: View {
    let title: String
    var subtitle: String?
    /// A second line under the subtitle, in the accent color (a game in progress).
    var status: String?
    var icon: String?
    var iconColor: Color?
    var chevron = false

    var body: some View {
        HStack {
            if let icon {
                Label { words } icon: {
                    Image(systemName: icon)
                        .font(.title3)
                        .foregroundStyle(iconColor.map(AnyShapeStyle.init) ?? AnyShapeStyle(.tint))
                }
                .labelStyle(TileLabelStyle())
            } else {
                words
            }
            if chevron {
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
        }
    }

    var words: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.headline)
            if let subtitle {
                Text(subtitle).font(.subheadline).opacity(0.75)
            }
            if let status {
                Text(status).font(.subheadline.weight(.medium)).foregroundStyle(.tint)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
