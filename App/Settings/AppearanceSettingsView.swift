import SwiftUI

/// Settings → Appearance: light or dark, the theme's color (`Theme`), the board's glass
/// (iOS / macOS 26), the timer and the digit keys' counts.
struct AppearanceSettingsView: View {
    @AppStorage("appearance") private var appearance: Appearance = .system
    @AppStorage(Theme.key) private var themeColor = ""
    @AppStorage(GlassHighlights.key) private var glass = true
    @AppStorage("showTimer") private var showTimer = true
    @AppStorage("digitCounts") private var digitCounts = true

    var body: some View {
        GlassPage(spacing: 24) {
            GlassSection {
                GlassChoiceRows(choices: Appearance.allCases, selection: $appearance) { $0.label }
            }
            GlassSection {
                ColorPicker("Color", selection: color, supportsOpacity: false)
                    .glassRow()
                if !themeColor.isEmpty {
                    Button("Default") { themeColor = "" }
                        .buttonStyle(GlassRowStyle())
                }
            }
            GlassSection {
                Group {
                    if GlassHighlights.isAvailable { Toggle("Glass", isOn: $glass) }
                    Toggle("Timer", isOn: $showTimer)
                    Toggle("Digit counts", isOn: $digitCounts)
                }
                .glassRow()
            }
        }
        .navigationTitle("Appearance")
    }

    private var color: Binding<Color> {
        Binding { Theme.color(hex: themeColor) } set: { themeColor = Theme.hex($0) }
    }
}
