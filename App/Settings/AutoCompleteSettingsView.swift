import SwiftUI

/// Settings → Auto-complete: the Finish button for endgames only singles are left in.
struct AutoCompleteSettingsView: View {
    @AppStorage("autoComplete") private var autoComplete = true
    @AppStorage("autoCompleteThreshold") private var autoCompleteThreshold = 15

    /// The cell counts the picker offers. A stored value off this list (none should be: the old
    /// stepper went 5 to 40 in fives too) still shows, so the picker never has nothing selected.
    var thresholds: [Int] {
        let steps = Array(stride(from: 5, through: 40, by: 5))
        return steps.contains(autoCompleteThreshold) ? steps : (steps + [autoCompleteThreshold]).sorted()
    }

    var body: some View {
        Form {
            Section {
                Toggle("Offer autocomplete", isOn: $autoComplete)
                if autoComplete {
                    Picker("Remaining cells", selection: $autoCompleteThreshold) {
                        ForEach(thresholds, id: \.self) { Text("\($0)").tag($0) }
                    }
                }
            } footer: {
                Text("Offer to autocomplete a game with only obvious moves.")
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Auto-complete")
    }
}
