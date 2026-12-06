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
            } footer: {
                Text("Tints the selected cell's row, column and box.")
            }
            Section {
                Toggle("Matching digits", isOn: $highlightSame)
            } footer: {
                Text("Tints every cell holding the selected cell's digit, or the digit chosen on the pad.")
            }
            Section {
                Toggle("Notes with that digit", isOn: $highlightNotes)
            } footer: {
                Text("Tints the cells with that digit among their notes, and draws the note bold.")
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Highlighting")
    }
}
