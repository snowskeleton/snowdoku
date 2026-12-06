import SwiftUI

/// Settings → Auto-complete: the Finish button for endgames only singles are left in.
struct AutoCompleteSettingsView: View {
    @AppStorage("autoComplete") private var autoComplete = true
    @AppStorage("autoCompleteThreshold") private var autoCompleteThreshold = 15

    var body: some View {
        Form {
            Section {
                Toggle("Offer to finish obvious endgames", isOn: $autoComplete)
                if autoComplete {
                    Stepper("When \(autoCompleteThreshold) or fewer cells remain", value: $autoCompleteThreshold, in: 5...40, step: 5)
                }
            } footer: {
                Text("Shows a Finish button near the end, when the rest is easy. Not on Beginner.")
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Auto-complete")
    }
}
