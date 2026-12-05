import SwiftUI

/// A toggle for one thing Smart Entry may use, with a line on what it means.
struct SmartEntryLogicToggle: View {
    let option: SmartEntryLogicOption
    @AppStorage private var isOn: Bool

    init(_ option: SmartEntryLogicOption) {
        self.option = option
        _isOn = AppStorage(wrappedValue: option.defaultOn, option.key)
    }

    var body: some View {
        Toggle(isOn: $isOn) {
            Text(option.title)
            Text(option.detail)
        }
    }
}
