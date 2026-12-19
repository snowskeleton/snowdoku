import SwiftUI

/// Shown once, the first time the app opens (existing players included): what Smart Entry does,
/// the looping examples, a practice row to try it, and Start Playing or Customize (its settings page).
struct SmartEntryIntroView: View {
    /// Set once the introduction has been closed, however it was closed.
    static let seenKey = "smartEntryIntroSeen"

    /// Whether to show it at launch: not seen yet. DEBUG builds skip it under UI tests and the
    /// launch arguments that open a screen or a game, and `-smartEntryIntro` always shows it.
    static var showsAtLaunch: Bool {
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-smartEntryIntro") { return true }
        if ProcessInfo.processInfo.environment["SNOWDOKU_SKIP_INTRO"] != nil { return false }
        let screens: Set = ["-demo", "-puzzle", "-drill", "-campaign", "-campaignPath", "-lesson", "-technique",
                            "-techniquesTab", "-statsTab", "-whatsNew", "-smartEntryPage", "-plusPage", "-settingsPage", "-dumpLessons", "-replay",
                            "-importPage", "-importImage"]
        if args.contains(where: screens.contains) { return false }
        #endif
        return !UserDefaults.standard.bool(forKey: seenKey)
    }

    /// Customize: close the introduction and open Smart Entry's settings page.
    var onCustomize: () -> Void = {}

    @AppStorage("smartEntry") private var smartEntry = true
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        NavigationStack {
            GlassPage(spacing: 24) {
                GlassSection {
                    Text(SmartEntryExamples.summary)
                        .font(.body)
                        .glassRow()
                }
                SmartEntryExamples()
                GlassSection(title: "Try it yourself") {
                    SmartEntryPracticeView().glassRow()
                }
                VStack(spacing: 12) {
                    Button {
                        smartEntry = true
                        Metrics.introFinished(customize: false)
                        dismiss()
                    } label: {
                        Text("Start Playing")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                    }
                    .glassProminentButton()
                    .controlSize(.large)
                    Button {
                        Metrics.introFinished(customize: true)
                        dismiss()
                        onCustomize()
                    } label: {
                        Text("Customize")
                            .frame(maxWidth: .infinity)
                    }
                    .glassButton()
                    .controlSize(.large)
                    Text("Change it any time in Settings → Entry.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
            }
            .navigationTitle("Meet Smart Entry")
            #if os(iOS)
            // A large title is cut off at the accessibility text sizes; the inline one fits.
            .navigationBarTitleDisplayMode(typeSize.isAccessibilitySize ? .inline : .automatic)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        // The Game Center access point would cover the Done button.
        .onAppear { GameCenter.shared.accessPointHidden = true }
        .onDisappear { GameCenter.shared.accessPointHidden = false }
        #if os(macOS)
        .frame(minWidth: 520, idealWidth: 560, minHeight: 640, idealHeight: 760)
        #endif
    }
}
