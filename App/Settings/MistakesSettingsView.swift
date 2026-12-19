import SwiftUI

/// Settings → Mistakes: what wrong digits and notes show, and when.
struct MistakesSettingsView: View {
    @AppStorage("mistakeMode") private var mistakeMode: MistakeMode = .conflicts
    @AppStorage("showNoteMistakes") private var showNoteMistakes = true
    @AppStorage("delayMistakes") private var delayMistakes = true

    var body: some View {
        GlassPage(spacing: 24) {
            // Only the choice that's picked is explained.
            GlassSection(footer: mistakeMode.detail) {
                LabeledContent("Highlight mistakes") {
                    Picker("Highlight mistakes", selection: $mistakeMode) {
                        ForEach(MistakeMode.allCases) { Text($0.label).tag($0) }
                    }
                    .labelsHidden()
                }
                .glassRow()
            }
            GlassSection(footer: "Show errors in candidates, not just entries.") {
                Toggle("Include notes", isOn: $showNoteMistakes).glassRow()
            }
            .disabled(mistakeMode == .off)
            GlassSection(footer: "Wait one move before marking a mistake.") {
                Toggle("Delay mistakes", isOn: $delayMistakes).glassRow()
            }
            .disabled(mistakeMode == .off)
        }
        .navigationTitle("Mistakes")
    }
}
