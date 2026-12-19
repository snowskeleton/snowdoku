import SwiftUI

/// Settings → Highlighting: what lights up around the selected cell or chosen digit, each with a
/// small board showing it.
struct HighlightingSettingsView: View {
    @AppStorage("highlightPeers") private var highlightPeers = true
    @AppStorage("highlightSame") private var highlightSame = true
    @AppStorage("highlightNotes") private var highlightNotes = true

    var body: some View {
        GlassPage(spacing: 24) {
            GlassSection(footer: "Shades the row, column and box of the cell you pick.") {
                Toggle("Row, column, and box", isOn: $highlightPeers).glassRow()
                HighlightExampleView(kind: .peers).glassRow()
            }
            GlassSection(footer: "Shades every cell with the same digit.") {
                Toggle("Matching digits", isOn: $highlightSame).glassRow()
                HighlightExampleView(kind: .sameDigit).glassRow()
            }
            GlassSection(footer: "Shades cells that have the digit in their notes.") {
                Toggle("Matching notes", isOn: $highlightNotes).glassRow()
                HighlightExampleView(kind: .notes).glassRow()
            }
        }
        .navigationTitle("Highlighting")
    }
}
