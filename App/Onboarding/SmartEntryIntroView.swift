import SwiftUI

/// Shown once, the first time the app opens (existing players included): what Smart Entry does,
/// the looping examples, a practice row to try it, and a choice to keep it on or turn it off.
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
                            "-techniquesTab", "-statsTab", "-whatsNew", "-smartEntryPage", "-dumpLessons", "-replay"]
        if args.contains(where: screens.contains) { return false }
        #endif
        return !UserDefaults.standard.bool(forKey: seenKey)
    }

    @AppStorage("smartEntry") private var smartEntry = true
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text(SmartEntryExamples.summary)
                        .font(.body)
                }
                SmartEntryExamples()
                Section {
                    SmartEntryPracticeView()
                } header: {
                    Text("Try it yourself")
                }
                Section {
                    Button {
                        smartEntry = true
                        dismiss()
                    } label: {
                        Text("Start Playing")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                    Button {
                        smartEntry = false
                        dismiss()
                    } label: {
                        Text("Turn Off Smart Entry")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderless)
                    .listRowBackground(Color.clear)
                } footer: {
                    Text("You can change this anytime in Settings → Smart Grid → Smart Entry.")
                        .frame(maxWidth: .infinity)
                        .multilineTextAlignment(.center)
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Meet Smart Entry")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 520, idealWidth: 560, minHeight: 640, idealHeight: 760)
        #endif
    }
}
