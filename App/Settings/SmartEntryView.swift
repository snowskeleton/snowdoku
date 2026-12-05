import SwiftUI

/// Settings → Smart Grid → Smart Entry: the toggle, what it may use to rule digits out, and
/// looping examples of what it does.
struct SmartEntryView: View {
    @AppStorage("smartEntry") private var smartEntry = true
    @AppStorage("smartEntrySkipsClashes") private var skipsClashes = true

    var body: some View {
        ScrollViewReader { proxy in
            Form {
                Section {
                    Toggle("Smart Entry", isOn: $smartEntry)
                } footer: {
                    Text(SmartEntryExamples.summary)
                }
                Section {
                    ForEach(SmartEntryLogicOption.allCases) { SmartEntryLogicToggle($0) }
                } header: {
                    Text("Ruling digits out")
                } footer: {
                    Text("What Smart Entry can use besides the digits already placed. Patterns count only once your notes show them.")
                }
                .disabled(!smartEntry)
                Section {
                    Toggle(isOn: $skipsClashes) {
                        Text("Skip notes that break a rule")
                        Text("Dragging a note across cells, or adding one to several selected cells, leaves out the cells where that digit is already placed in the row, column or box.")
                    }
                } header: {
                    Text("Notes in several cells")
                }
                .disabled(!smartEntry)
                SmartEntryExamples()
            }
            .formStyle(.grouped)
            #if DEBUG
            // -smartEntryPage bottom: open scrolled down, to screenshot the last demo.
            .task {
                if ProcessInfo.processInfo.arguments.contains("bottom") {
                    try? await Task.sleep(for: .milliseconds(300))
                    proxy.scrollTo("takeBack", anchor: .top)
                }
            }
            #endif
        }
        .navigationTitle("Smart Entry")
    }
}
