import SwiftUI

/// Settings → Analytics: the switch for anonymous usage data (`Metrics`) and solve reports
/// (`ReportUploader`).
struct AnalyticsSettingsView: View {
    @AppStorage(Metrics.disabledKey) private var disabled = false

    var body: some View {
        GlassPage(spacing: 24) {
            GlassSection(footer: disabled
                         ? "Nothing is sent."
                         : "Sends what you play and which settings you use, so we can see what to improve. Finished puzzles also send a solve report: the puzzle, which technique each move took and how long, and your solver level, so we can learn how hard each technique really is. Nothing identifies you, and it's never sold or shared.") {
                Toggle("Share Usage Data", isOn: Binding(get: { !disabled }, set: { Metrics.setDisabled(!$0) })).glassRow()
            }
            #if os(iOS)
            if Ads.shared.privacyOptionsRequired {
                GlassSection(footer: "Change what you agreed to for ads.") {
                    Button("Ad Privacy Choices") { Task { await Ads.shared.showPrivacyOptions() } }
                        .foregroundStyle(.tint)
                }
            }
            #endif
            GlassSection {
                NavigationLink("Privacy Policy") { PrivacyPolicyView() }
                    .buttonStyle(GlassRowStyle(chevron: true))
            }
        }
        .navigationTitle("Analytics")
    }
}
