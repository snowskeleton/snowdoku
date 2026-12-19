import SwiftUI

/// What changed in each version, newest first, shown as a sheet from Settings.
struct WhatsNewView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                if Changelog.entries.isEmpty {
                    Text("No notes yet.")
                        .foregroundStyle(.secondary)
                }
                ForEach(Changelog.entries) { entry in
                    Section {
                        if let summary = entry.summary {
                            Text(summary)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        ForEach(entry.items, id: \.self) { item in
                            // Not a Label: a list sets aside a full icon's width for the small bullet.
                            HStack(alignment: .firstTextBaseline, spacing: 10) {
                                Image(systemName: "circle.fill")
                                    .font(.system(size: 6))
                                    .foregroundStyle(.secondary)
                                    // Level with the middle of a lowercase letter, not sitting on the baseline.
                                    .alignmentGuide(.firstTextBaseline) { $0[.bottom] + 4 }
                                Text(item)
                            }
                        }
                    } header: {
                        // Stacked when side by side would break the words.
                        ViewThatFits(in: .horizontal) {
                            HStack(alignment: .firstTextBaseline) {
                                Text("Version \(entry.version)").fixedSize()
                                Spacer()
                                if let date = entry.displayDate { Text(date).fixedSize() }
                            }
                            VStack(alignment: .leading) {
                                Text("Version \(entry.version)")
                                if let date = entry.displayDate { Text(date) }
                            }
                        }
                    }
                }
            }
            .navigationTitle("What's New")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 420, minHeight: 420)
        #endif
    }
}
