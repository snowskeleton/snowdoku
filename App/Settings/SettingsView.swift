import SwiftUI
import SudokuCore

/// Settings: Snowdoku Plus (iOS), the play style preset, a page per category, the TestFlight beta
/// link (hidden in TestFlight builds), and the rest.
struct SettingsView: View {
    @AppStorage("showTimer") private var showTimer = true
    @State private var showWhatsNew = false

    /// The public TestFlight link of the "All Users - External" group.
    static let testFlightURL = URL(string: "https://testflight.apple.com/join/yGquwMmc")!

    var body: some View {
        Form {
            #if os(iOS)
            if Plus.isOffered {
                Section {
                    NavigationLink(value: SettingsRoute.plus) {
                        Label("Snowdoku Plus", systemImage: "sparkles")
                    }
                } footer: {
                    Text(Plus.shared.isActive ? Plus.thanks : "Play without ads.")
                }
            }
            #endif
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
            if BuildChannel.current != "testflight" {
                Section {
                    Link(destination: Self.testFlightURL) {
                        Label("Join the Beta", systemImage: "testtube.2")
                    }
                } footer: {
                    Text("Get each night's build through TestFlight and try new features first.")
                }
            }
            Section {
                NavigationLink(value: SettingsRoute.analytics) {
                    Label("Analytics", systemImage: "chart.bar")
                }
                NavigationLink(value: SettingsRoute.about) {
                    Label("About", systemImage: "info.circle")
                }
            }
            if ReportAdmin.shared.isAvailable {
                Section {
                    NavigationLink(value: SettingsRoute.reportData) {
                        Label("Report Data", systemImage: "server.rack")
                    }
                } footer: {
                    Text("Solve reports on the server. Only on your devices.")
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
            if ProcessInfo.processInfo.arguments.contains("-reportDataPage") { SettingsNavigation.shared.path = [.reportData] }
            #if os(iOS)
            if ProcessInfo.processInfo.arguments.contains("-plusPage") { SettingsNavigation.shared.path = [.plus] }
            #endif
        }
        #endif
    }
}
