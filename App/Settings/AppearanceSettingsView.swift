import SwiftUI

/// Settings → Appearance: light or dark, the board's glass (iOS / macOS 26) and the timer.
struct AppearanceSettingsView: View {
    @AppStorage("appearance") private var appearance: Appearance = .system
    @AppStorage(GlassHighlights.key) private var glass = true
    @AppStorage("showTimer") private var showTimer = true

    var body: some View {
        GlassPage(spacing: 24) {
            GlassSection {
                GlassChoiceRows(choices: Appearance.allCases, selection: $appearance) { $0.label }
            }
            GlassSection {
                Group {
                    if GlassHighlights.isAvailable { Toggle("Glass", isOn: $glass) }
                    Toggle("Timer", isOn: $showTimer)
                }
                .glassRow()
            }
        }
        .navigationTitle("Appearance")
    }
}
