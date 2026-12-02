import SwiftUI

/// The Smart Entry examples, as Form sections: two looping demos and how to take a digit back.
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
            Text("Tap the same digit on it again, and the digit and its note come out. To put it back, note it there again, then tap it.")
                .font(.callout)
        } header: {
            Text("Changed your mind?")
        }
        .id("takeBack")
    }
}
