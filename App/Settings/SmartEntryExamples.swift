import SwiftUI

/// The three looping Smart Entry examples, as Form sections. Shared by the settings page and the
/// first-launch introduction.
struct SmartEntryExamples: View {
    static let summary = "Stay in Notes the whole game. When you tap the last note left, it goes in as a digit instead of disappearing."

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
            SmartEntryDemoView(demo: .doubleTap)
                .padding(.vertical, 8)
        } header: {
            Text("Double-tap to enter a digit")
        } footer: {
            Text("Already know the answer? Choose the digit on the notes pad and double-tap the cell. The first tap adds the note, and the second enters it.")
        }
        .id("doubleTap")
    }
}
