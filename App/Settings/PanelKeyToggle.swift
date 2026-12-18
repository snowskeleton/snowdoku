import SwiftUI

/// A toggle that shows or hides one control panel key, with a line on what the key does.
struct PanelKeyToggle: View {
    let option: PanelKeyOption
    @AppStorage private var isOn: Bool

    init(_ option: PanelKeyOption) {
        self.option = option
        _isOn = AppStorage(wrappedValue: true, option.key)
    }

    var body: some View {
        Toggle(isOn: $isOn) {
            Text(option.title)
            Text(option.detail)
        }
        // A two-line label reads as no label at all to VoiceOver in a grouped form.
        .accessibilityLabel(option.title)
        .accessibilityHint(option.detail)
    }
}
