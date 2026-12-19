import SwiftUI

/// Settings → Mistakes: what wrong digits and notes show, and when.
struct MistakesSettingsView: View {
    @AppStorage("mistakeMode") private var mistakeMode: MistakeMode = .conflicts
    @AppStorage("showNoteMistakes") private var showNoteMistakes = true
    @AppStorage("delayMistakes") private var delayMistakes = true

    var body: some View {
        Form {
            Section {
                Picker("Highlight mistakes", selection: $mistakeMode) {
                    ForEach(MistakeMode.allCases) { Text($0.label).tag($0) }
                }
            } footer: {
                // Only the choice that's picked is explained.
                if let detail = mistakeMode.detail { Text(detail) }
            }
            Section {
                Toggle("Include notes", isOn: $showNoteMistakes)
            } footer: {
                Text("Show errors in candidates, not just entries.")
            }
            .disabled(mistakeMode == .off)
            Section {
                Toggle("Delay mistakes", isOn: $delayMistakes)
            } footer: {
                Text("Wait one move before marking a mistake.")
            }
            .disabled(mistakeMode == .off)
        }
        .formStyle(.grouped)
        .navigationTitle("Mistakes")
    }
}
