import SwiftUI

/// The pages inside Settings, so other screens can open one (the Smart Entry introduction's
/// Customize button opens Smart Grid → Smart Entry).
enum SettingsRoute: Hashable {
    case smartGrid
    case smartEntry

    @ViewBuilder var destination: some View {
        switch self {
        case .smartGrid: SmartGridView()
        case .smartEntry: SmartEntryView()
        }
    }
}

/// The Settings navigation path, shared by the Settings tab (iOS) and the Settings window (macOS).
@MainActor @Observable final class SettingsNavigation {
    static let shared = SettingsNavigation()
    var path: [SettingsRoute] = []
}
