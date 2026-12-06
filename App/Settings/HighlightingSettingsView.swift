import SwiftUI

/// Settings → Highlighting: what lights up around the selected cell or chosen digit.
struct HighlightingSettingsView: View {
    @AppStorage("highlightPeers") private var highlightPeers = true
    @AppStorage("highlightSame") private var highlightSame = true
    @AppStorage("highlightNotes") private var highlightNotes = true

    var body: some View {
        Form {
            Section {
                Toggle("Row, column, and box", isOn: $highlightPeers)
                Toggle("Matching digits", isOn: $highlightSame)
                Toggle("Notes with that digit", isOn: $highlightNotes)
            } footer: {
                Text("The selected cell's row, column and box; the other cells holding its digit, or the digit chosen on the pad; and the cells with that digit among their notes, with the note drawn bold.")
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Highlighting")
    }
}
