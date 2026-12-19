import SwiftUI

/// The Smart Entry examples, as glass sections: three looping demos (the last in a house, the last in
/// a cell, tap and hold) and how to take a digit back.
/// Shared by the settings page and the first-launch introduction.
struct SmartEntryExamples: View {
    static let summary = "Automatically switch between candidates and full entries based on your notes."

    var body: some View {
        GlassSection(title: "Last spot", footer: "When a digit has one spot left in a row, column or box, tap the digit in that spot to place it.") {
            SmartEntryDemoView(demo: .house)
                .padding(.vertical, 8)
                .glassRow()
        }
        GlassSection(title: "Last note", footer: "When a cell has one note left, tap that note's digit to place it.") {
            SmartEntryDemoView(demo: .cell)
                .padding(.vertical, 8)
                .glassRow()
        }
        GlassSection(title: "Force a digit", footer: "Tap and hold. Hold the cell, or hold the digit.") {
            SmartEntryDemoView(demo: .hold)
                .padding(.vertical, 8)
                .glassRow()
        }
        GlassSection(title: "Take back") {
            Text("Tap the digit again.")
                .font(.callout)
                .glassRow()
        }
        .id("takeBack")
    }
}
