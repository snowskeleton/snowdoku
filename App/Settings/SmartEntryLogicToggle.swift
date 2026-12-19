import SwiftUI

/// A toggle for one thing Smart Entry may use. Its `detail` goes to VoiceOver only: on screen the
/// lines under each toggle were too much text.
struct SmartEntryLogicToggle: View {
    let option: SmartEntryLogicOption
    @AppStorage private var isOn: Bool

    init(_ option: SmartEntryLogicOption) {
        self.option = option
        _isOn = AppStorage(wrappedValue: true, option.key)
    }

    var body: some View {
        Toggle(option.title, isOn: $isOn)
            .accessibilityHint(option.detail)
    }
}
