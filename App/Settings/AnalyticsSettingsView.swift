import SwiftUI

/// Settings → Analytics: the switch for anonymous usage data (`Metrics`).
struct AnalyticsSettingsView: View {
    @AppStorage(Metrics.disabledKey) private var disabled = false

    var body: some View {
        Form {
            Section {
                Toggle("Share Usage Data", isOn: Binding(get: { !disabled }, set: { Metrics.setDisabled(!$0) }))
            } footer: {
                Text(disabled
                     ? "Nothing is sent."
                     : "Sends what you play and which settings you use, so we can see what to improve. Nothing identifies you, and it's never sold or shared.")
            }
            Section {
                NavigationLink("Privacy Policy") { PrivacyPolicyView() }
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Analytics")
    }
}
