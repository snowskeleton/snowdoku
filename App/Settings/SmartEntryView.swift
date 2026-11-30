import SwiftUI

/// Settings → Smart Grid → Smart Entry: the toggle, and two looping examples of what it does.
struct SmartEntryView: View {
    @AppStorage("smartEntry") private var smartEntry = true

    var body: some View {
        ScrollViewReader { proxy in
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
                SmartEntryDemoView(demo: .doubleTap)
                    .padding(.vertical, 8)
            } header: {
                Text("Double-tap to enter a digit")
            } footer: {
                Text("Already know the answer? Choose the digit on the notes pad and double-tap the cell. The first tap adds the note, and the second enters it.")
            }
            .id("doubleTap")
            Section {
                Label("Nothing fills in by itself. A digit goes in only when you tap its note.", systemImage: "hand.tap")
                Label("It goes by your notes, not the answer. A wrong note can enter a wrong digit.", systemImage: "exclamationmark.triangle")
                Label("Drills and lessons leave it off, so you practice finding the digit yourself.", systemImage: "graduationcap")
            } header: {
                Text("Good to know")
            }
            .font(.callout)
        }
        .formStyle(.grouped)
        #if DEBUG
        // -smartEntryPage bottom: open scrolled down, to screenshot the last demo.
        .task {
            if ProcessInfo.processInfo.arguments.contains("bottom") {
                try? await Task.sleep(for: .milliseconds(300))
                proxy.scrollTo("doubleTap", anchor: .top)
            }
        }
        #endif
        }
        .navigationTitle("Smart Entry")
    }
}
