import SwiftUI

/// The Smart Entry examples, as Form sections: three looping demos (the last in a house, the last in
/// a cell, tap and hold) and how to take a digit back.
/// Shared by the settings page and the first-launch introduction.
struct SmartEntryExamples: View {
    static let summary = "The pad adds notes. When only one digit can fit in a cell, tapping that digit places it."

    var body: some View {
        Section {
            SmartEntryDemoView(demo: .house)
                .padding(.vertical, 8)
        } header: {
            Text("The last one in a row, column, or box")
        } footer: {
            Text("When a digit has one spot left in a row, column or box, tap the digit in that spot to place it.")
        }
        Section {
            SmartEntryDemoView(demo: .cell)
                .padding(.vertical, 8)
        } header: {
            Text("The last one in a cell")
        } footer: {
            Text("When a cell has one note left, tap that note's digit to place it.")
        }
        Section {
            SmartEntryDemoView(demo: .hold)
                .padding(.vertical, 8)
        } header: {
            Text("Want a digit in anyway?")
        } footer: {
            Text("Tap and hold. Hold the cell, or hold the digit.")
        }
        Section {
            Text("Tap the same digit again to take it out.")
                .font(.callout)
        } header: {
            Text("Changed your mind?")
        }
        .id("takeBack")
    }
}
