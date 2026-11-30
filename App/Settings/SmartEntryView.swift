import SwiftUI

/// Settings → Smart Grid → Smart Entry: the toggle, and two looping examples of what it does.
struct SmartEntryView: View {
    @AppStorage("smartEntry") private var smartEntry = true

    var body: some View {
        Form {
            Section {
                Toggle("Smart Entry", isOn: $smartEntry)
            } footer: {
                Text("Stay in Notes the whole game. When you tap the last note left, it goes in as a digit instead of disappearing.")
            }
            Section {
                SmartEntryDemoView(demo: .house)
                    .padding(.vertical, 8)
            } header: {
                Text("The last one in a row, column or box")
            } footer: {
                Text("Clear a digit's notes from a row, column or box until one is left. Tapping that last one enters it.")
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
                Label("Nothing fills in by itself. A digit goes in only when you tap its note.", systemImage: "hand.tap")
                Label("Tap a note you just added and it comes back out, so a stray touch never enters a digit.", systemImage: "arrow.uturn.backward")
                Label("It goes by your notes, not the answer. A wrong note can enter a wrong digit.", systemImage: "exclamationmark.triangle")
                Label("Drills and lessons leave it off, so you practice finding the digit yourself.", systemImage: "graduationcap")
            } header: {
                Text("Good to know")
            }
            .font(.callout)
        }
        .formStyle(.grouped)
        .navigationTitle("Smart Entry")
    }
}
