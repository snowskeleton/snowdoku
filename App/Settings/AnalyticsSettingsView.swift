import SwiftUI

/// Settings → Analytics: the switch for anonymous usage data (`Metrics`) and solve reports
/// (`ReportUploader`).
struct AnalyticsSettingsView: View {
    @AppStorage(Metrics.disabledKey) private var disabled = false

    var body: some View {
        Form {
            Section {
                Toggle("Share Usage Data", isOn: Binding(get: { !disabled }, set: { Metrics.setDisabled(!$0) }))
            } footer: {
                Text(disabled
                     ? "Nothing is sent."
                     : "Sends what you play and which settings you use, so we can see what to improve. Finished puzzles also send a solve report: the puzzle, which technique each move took and how long, and your solver level, so we can learn how hard each technique really is. Nothing identifies you, and it's never sold or shared.")
            }
            Section {
                NavigationLink("Privacy Policy") { PrivacyPolicyView() }
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Analytics")
    }
}
