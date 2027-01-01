import SwiftUI

/// Settings → Appearance: light or dark, the theme's color (`Theme`), the board's glass
/// (iOS / macOS 26), the timer, the digit keys' counts and
/// numbers arriving in bubbles (`Deal`).
struct AppearanceSettingsView: View {
    @AppStorage("appearance") private var appearance: Appearance = .system
    @AppStorage(Theme.key) private var themeColor = ""
    @AppStorage(GlassHighlights.key) private var glass = true
    @AppStorage("showTimer") private var showTimer = true
    @AppStorage("digitCounts") private var digitCounts = true
    @AppStorage(Deal.key) private var animatedNumbers = true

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
                    Toggle("Animated numbers", isOn: $animatedNumbers)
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
