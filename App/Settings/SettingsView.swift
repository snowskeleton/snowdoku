import SwiftUI
import SudokuCore

/// Settings: the play style preset, a page per category, and the rest.
struct SettingsView: View {
    @AppStorage("showTimer") private var showTimer = true
    @State private var showWhatsNew = false

    var body: some View {
        Form {
            PlayStylePicker()
            Section {
                NavigationLink(value: SettingsRoute.entry) {
                    Label("Entry", systemImage: "square.and.pencil")
                }
                NavigationLink(value: SettingsRoute.highlighting) {
                    Label("Highlighting", systemImage: "highlighter")
                }
                NavigationLink(value: SettingsRoute.mistakes) {
                    Label("Mistakes", systemImage: "exclamationmark.triangle")
                }
                NavigationLink(value: SettingsRoute.autoComplete) {
                    Label("Auto-complete", systemImage: "flag.checkered")
                }
            }
            Section("Display") {
                Toggle("Show timer", isOn: $showTimer)
            }
            Section {
                NavigationLink(value: SettingsRoute.analytics) {
                    Label("Analytics", systemImage: "chart.bar")
                }
                NavigationLink(value: SettingsRoute.about) {
                    Label("About", systemImage: "info.circle")
                }
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Settings")
        .sheet(isPresented: $showWhatsNew) { WhatsNewView() }
        .navigationDestination(for: SettingsRoute.self) { $0.destination }
        #if DEBUG
        .task {
            if ProcessInfo.processInfo.arguments.contains("-whatsNew") { showWhatsNew = true }
            if ProcessInfo.processInfo.arguments.contains("-smartEntryPage") { SettingsNavigation.shared.path = [.entry, .smartEntry] }
        }
        #endif
    }
}
