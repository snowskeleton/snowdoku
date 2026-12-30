#if os(iOS)
import SwiftUI

/// Settings → Ads: on and locked, until Snowdoku Plus or a gift link unlocks it. Then it's off, and anyone who
/// wants the ads can turn them back on.
struct AdsToggle: View {
    @AppStorage(Ads.showsKey) private var wanted = false

    var body: some View {
        let unlocked = Ads.isUnlocked
        Toggle(isOn: Binding(get: { Ads.areOn(unlocked: unlocked, wanted: wanted) }, set: { wanted = $0 })) {
            RowLabel("Ads", systemImage: "megaphone")
        }
        .disabled(!unlocked)
    }
}

#if DEBUG
/// Debug builds only: try any `AdGroup`.
struct AdGroupPicker: View {
    @AppStorage(AdGroup.key) private var group: AdGroup = .grandfathered

    var body: some View {
        LabeledContent("Ad group (debug)") {
            Picker("Ad group (debug)", selection: $group) {
                ForEach(AdGroup.allCases, id: \.self) { Text($0.rawValue.capitalized).tag($0) }
            }
            .labelsHidden()
        }
    }
}
#endif
#endif
