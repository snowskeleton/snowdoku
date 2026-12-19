import SwiftUI

/// The open-source code the app ships with.
struct LicensesView: View {
    var body: some View {
        Form {
            Section {
                Link("Aptabase Swift SDK", destination: URL(string: "https://github.com/aptabase/aptabase-swift/blob/main/LICENSE")!)
            } header: {
                Text("MIT License")
            } footer: {
                Text("Sends the anonymous usage data.")
            }
            #if os(iOS)
            Section {
                Link("RevenueCat SDK", destination: URL(string: "https://github.com/RevenueCat/purchases-ios/blob/main/LICENSE")!)
            } header: {
                Text("MIT License")
            } footer: {
                Text("Handles the Snowdoku Plus subscription.")
            }
            #endif
        }
        .formStyle(.grouped)
        .navigationTitle("Licenses")
    }
}
