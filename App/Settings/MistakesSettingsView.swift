import SwiftUI

/// Settings → Mistakes: what wrong digits and notes show, and when.
struct MistakesSettingsView: View {
    @AppStorage("mistakeMode") private var mistakeMode: MistakeMode = .conflicts
    @AppStorage("showNoteMistakes") private var showNoteMistakes = true
    @AppStorage("delayMistakes") private var delayMistakes = true

    var body: some View {
        Form {
            Section {
                Picker("Show mistakes", selection: $mistakeMode) {
                    ForEach(MistakeMode.allCases) { Text($0.label).tag($0) }
                }
            } footer: {
                Text("Rule conflicts marks a digit already in the same row, column or box. Check against solution marks any wrong digit and counts mistakes in the header.")
            }
            Section {
                Toggle("Include notes", isOn: $showNoteMistakes)
            } footer: {
                Text("A note turns red when its digit is already placed in the same row, column or box. Notes are only checked for rule conflicts, never against the solution.")
            }
            .disabled(mistakeMode == .off)
            Section {
                Toggle("Delay mistakes", isOn: $delayMistakes)
            } footer: {
                Text("A digit that would be marked as a mistake isn't marked or counted until your next move, which stops so you can see it. Fix it first and it never counts.")
            }
            .disabled(mistakeMode == .off)
        }
        .formStyle(.grouped)
        .navigationTitle("Mistakes")
    }
}
