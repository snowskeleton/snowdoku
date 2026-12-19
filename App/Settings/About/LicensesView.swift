import SwiftUI

/// The open-source code the app ships with.
struct LicensesView: View {
    var body: some View {
        GlassPage(spacing: 24) {
            GlassSection(title: "MIT License", footer: "Sends the anonymous usage data.") {
                Link("Aptabase Swift SDK", destination: URL(string: "https://github.com/aptabase/aptabase-swift/blob/main/LICENSE")!)
                    .foregroundStyle(.tint)
            }
            #if os(iOS)
            GlassSection(title: "MIT License", footer: "Handles the Snowdoku Plus subscription.") {
                Link("RevenueCat SDK", destination: URL(string: "https://github.com/RevenueCat/purchases-ios/blob/main/LICENSE")!)
                    .foregroundStyle(.tint)
            }
            #endif
        }
        .navigationTitle("Licenses")
    }
}
