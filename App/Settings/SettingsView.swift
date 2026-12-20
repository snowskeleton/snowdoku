import SwiftUI
import SudokuCore

/// Settings: Snowdoku Plus (iOS), the play style preset, a page per category, the TestFlight beta
/// link (hidden in TestFlight builds), and the rest.
struct SettingsView: View {
    @AppStorage("showTimer") private var showTimer = true
    @AppStorage("appearance") private var appearance: Appearance = .system
    @AppStorage(GlassHighlights.key) private var glass = true
    @State private var showWhatsNew = false

    /// The public TestFlight link of the "All Users - External" group.
    static let testFlightURL = URL(string: "https://testflight.apple.com/join/yGquwMmc")!

    var body: some View {
        GlassPage(spacing: 24) {
            #if os(iOS)
            if Plus.isOffered {
                GlassSection(footerText: Text(Plus.shared.isActive ? Plus.thanks : "Play without ads.")) {
                    NavigationLink(value: SettingsRoute.plus) {
                        RowLabel("Snowdoku Plus", systemImage: "sparkles")
                    }
                    .buttonStyle(GlassRowStyle(chevron: true))
                }
            }
            #endif
            PlayStylePicker()
            GlassSection {
                Group {
                    NavigationLink(value: SettingsRoute.entry) {
                        RowLabel("Entry", systemImage: "square.and.pencil")
                    }
                    NavigationLink(value: SettingsRoute.highlighting) {
                        RowLabel("Highlighting", systemImage: "highlighter")
                    }
                    NavigationLink(value: SettingsRoute.mistakes) {
                        RowLabel("Mistakes", systemImage: "exclamationmark.triangle")
                    }
                    NavigationLink(value: SettingsRoute.autoComplete) {
                        RowLabel("Auto-complete", systemImage: "flag.checkered")
                    }
                }
                .buttonStyle(GlassRowStyle(chevron: true))
            }
            GlassSection(title: "Display") {
                Group {
                    LabeledContent("Appearance") {
                        Picker("Appearance", selection: $appearance) {
                            ForEach(Appearance.allCases) { Text($0.label).tag($0) }
                        }
                        .labelsHidden()
                    }
                    if GlassHighlights.isAvailable { Toggle("Glass", isOn: $glass) }
                    Toggle("Timer", isOn: $showTimer)
                }
                .glassRow()
            }
            if BuildChannel.current != "testflight" {
                GlassSection(footer: "Nightly builds on TestFlight.") {
                    Link(destination: Self.testFlightURL) {
                        RowLabel("Join the Beta", systemImage: "testtube.2")
                    }
                }
            }
            GlassSection {
                Group {
                    NavigationLink(value: SettingsRoute.analytics) {
                        RowLabel("Analytics", systemImage: "chart.bar")
                    }
                    NavigationLink(value: SettingsRoute.about) {
                        RowLabel("About", systemImage: "info.circle")
                    }
                }
                .buttonStyle(GlassRowStyle(chevron: true))
            }
            if ReportAdmin.shared.isAvailable {
                GlassSection(footer: "Solve reports on the server. Only on your devices.") {
                    NavigationLink(value: SettingsRoute.reportData) {
                        RowLabel("Report Data", systemImage: "server.rack")
                    }
                    .buttonStyle(GlassRowStyle(chevron: true))
                }
            }
        }
        .navigationTitle("Settings")
        .sheet(isPresented: $showWhatsNew) { WhatsNewView() }
        .navigationDestination(for: SettingsRoute.self) { $0.destination }
        #if DEBUG
        .task {
            if ProcessInfo.processInfo.arguments.contains("-whatsNew") { showWhatsNew = true }
            if ProcessInfo.processInfo.arguments.contains("-smartEntryPage") { SettingsNavigation.shared.path = [.entry, .smartEntry] }
            if ProcessInfo.processInfo.arguments.contains("-reportDataPage") { SettingsNavigation.shared.path = [.reportData] }
            // `-settingsPage [entry|highlighting|mistakes|autoComplete|analytics|about]`: open Settings, or one of its pages.
            let args = ProcessInfo.processInfo.arguments
            if let i = args.firstIndex(of: "-settingsPage"), i + 1 < args.count {
                let pages: [String: SettingsRoute] = ["entry": .entry, "highlighting": .highlighting, "mistakes": .mistakes,
                                                      "autoComplete": .autoComplete, "analytics": .analytics, "about": .about]
                if let page = pages[args[i + 1]] { SettingsNavigation.shared.path = [page] }
            }
            #if os(iOS)
            if ProcessInfo.processInfo.arguments.contains("-plusPage") { SettingsNavigation.shared.path = [.plus] }
            #endif
        }
        #endif
    }
}
