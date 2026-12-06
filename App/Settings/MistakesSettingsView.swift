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
                Text("Rule conflicts: red when a digit repeats in a row, column or box. Wrong digits: red when a digit is wrong, with a count at the top.")
            }
            Section {
                Toggle("Include notes", isOn: $showNoteMistakes)
            } footer: {
                Text("A note turns red when its row, column or box already has that digit.")
            }
            .disabled(mistakeMode == .off)
            Section {
                Toggle("Delay mistakes", isOn: $delayMistakes)
            } footer: {
                Text("A wrong digit isn't marked or counted until your next move, which pauses so you can see it. Fix the digit before then and it never counts.")
            }
            .disabled(mistakeMode == .off)
        }
        .formStyle(.grouped)
        .navigationTitle("Mistakes")
    }
}
