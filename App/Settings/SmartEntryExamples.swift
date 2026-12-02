import SwiftUI

/// The Smart Entry examples, as Form sections: three looping demos (the last in a house, the last in
/// a cell, tap and hold) and how to take a digit back.
/// Shared by the settings page and the first-launch introduction.
struct SmartEntryExamples: View {
    static let summary = "The number pad enters notes. When you've ruled out everything else, tapping the digit that's left puts it in."

    var body: some View {
        Section {
            SmartEntryDemoView(demo: .house)
                .padding(.vertical, 8)
        } header: {
            Text("The last one in a row, column, or box")
        } footer: {
            Text("Clear a digit's notes from a row, column, or box until one is left. Tapping that last one enters it.")
        }
        Section {
            SmartEntryDemoView(demo: .cell)
                .padding(.vertical, 8)
        } header: {
            Text("The last one in a cell")
        } footer: {
            Text("Remove a cell's notes until one is left. Tapping that last one enters it.")
        }
        Section {
            SmartEntryDemoView(demo: .hold)
                .padding(.vertical, 8)
        } header: {
            Text("Want to enter a digit that doesn't fit these rules?")
        } footer: {
            Text("Tap and hold. With a digit chosen, hold the cell; with a cell selected, hold the digit. It goes in as a digit, even when Smart Entry can't prove it.")
        }
        Section {
            Text("Tap the same digit on it again, and the digit and its note come out. To put it back, note it there again, then tap it.")
                .font(.callout)
        } header: {
            Text("Changed your mind?")
        }
        .id("takeBack")
    }
}
