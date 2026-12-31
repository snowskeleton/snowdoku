import SwiftUI
import SudokuCore

/// Settings: Snowdoku Plus (iOS), the play style preset, a page per category, the TestFlight beta
/// link (hidden in TestFlight builds), and the rest.
struct SettingsView: View {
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
                    AdsToggle().glassRow()
                    #if DEBUG
                    if Ads.isEnabled { AdGroupPicker().glassRow() }
                    #endif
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
            GlassSection {
                Group {
                    NavigationLink(value: SettingsRoute.appearance) {
                        RowLabel("Appearance", systemImage: "circle.lefthalf.filled")
                    }
                    NavigationLink(value: SettingsRoute.reminders) {
                        RowLabel("Reminders", systemImage: "bell")
                    }
                }
                .buttonStyle(GlassRowStyle(chevron: true))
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
                GlassSection(footer: "Only on your devices.") {
                    Group {
                        NavigationLink(value: SettingsRoute.reportData) {
                            RowLabel("Report Data", systemImage: "server.rack")
                        }
                        NavigationLink(value: SettingsRoute.giftLinks) {
                            RowLabel("Gift Links", systemImage: "gift")
                        }
                    }
                    .buttonStyle(GlassRowStyle(chevron: true))
                }
            }
            if DealSettingsView.isAvailable {
                GlassSection {
                    NavigationLink(value: SettingsRoute.dealing) {
                        RowLabel("Dealing", systemImage: "circle.grid.3x3")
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
            if ProcessInfo.processInfo.arguments.contains("-giftLinksPage") { SettingsNavigation.shared.path = [.giftLinks] }
            // `-settingsPage [entry|highlighting|mistakes|autoComplete|appearance|reminders|analytics|about|dealing]`: open Settings, or one of its pages.
            let args = ProcessInfo.processInfo.arguments
            if let i = args.firstIndex(of: "-settingsPage"), i + 1 < args.count {
                let pages: [String: SettingsRoute] = ["entry": .entry, "highlighting": .highlighting, "mistakes": .mistakes,
                                                      "autoComplete": .autoComplete, "appearance": .appearance, "reminders": .reminders, "analytics": .analytics, "about": .about, "dealing": .dealing]
                if let page = pages[args[i + 1]] { SettingsNavigation.shared.path = [page] }
            }
            #if os(iOS)
            if ProcessInfo.processInfo.arguments.contains("-plusPage") { SettingsNavigation.shared.path = [.plus] }
            #endif
        }
        #endif
    }
}
