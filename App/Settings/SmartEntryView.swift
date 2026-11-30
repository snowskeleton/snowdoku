import SwiftUI

/// Settings → Smart Grid → Smart Entry: the toggle, and looping examples of what it does.
struct SmartEntryView: View {
    @AppStorage("smartEntry") private var smartEntry = true

    var body: some View {
        ScrollViewReader { proxy in
            Form {
                Section {
                    Toggle("Smart Entry", isOn: $smartEntry)
                } footer: {
                    Text(SmartEntryExamples.summary)
                }
                SmartEntryExamples()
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
