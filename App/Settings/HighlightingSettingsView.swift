import SwiftUI

/// Settings → Highlighting: what lights up around the selected cell or chosen digit, each with a
/// small board showing it.
struct HighlightingSettingsView: View {
    @AppStorage("highlightPeers") private var highlightPeers = true
    @AppStorage("highlightSame") private var highlightSame = true
    @AppStorage("highlightNotes") private var highlightNotes = true

    var body: some View {
        Form {
            Section {
                Toggle("Row, column, and box", isOn: $highlightPeers)
                HighlightExampleView(kind: .peers)
            } footer: {
                Text("Shades the row, column and box of the cell you pick.")
            }
            Section {
                Toggle("Matching digits", isOn: $highlightSame)
                HighlightExampleView(kind: .sameDigit)
            } footer: {
                Text("Shades every cell with the same digit.")
            }
            Section {
                Toggle("Notes with that digit", isOn: $highlightNotes)
                HighlightExampleView(kind: .notes)
            } footer: {
                Text("Shades cells that have the digit in their notes.")
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Highlighting")
    }
}
