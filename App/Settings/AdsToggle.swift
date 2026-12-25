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
#endif
