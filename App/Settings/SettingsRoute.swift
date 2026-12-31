import SwiftUI

/// The pages inside Settings, so other screens can open one (the Smart Entry introduction's
/// Customize button opens Entry → Smart Entry).
enum SettingsRoute: Hashable {
    case entry
    case smartEntry
    case highlighting
    case mistakes
    case autoComplete
    case appearance
    case reminders
    case analytics
    case about
    case reportData
    case giftLinks
    case dealing
    #if os(iOS)
    case plus
    #endif

    @MainActor @ViewBuilder var destination: some View {
        switch self {
        case .entry: EntrySettingsView()
        case .smartEntry: SmartEntryView()
        case .highlighting: HighlightingSettingsView()
        case .mistakes: MistakesSettingsView()
        case .autoComplete: AutoCompleteSettingsView()
        case .appearance: AppearanceSettingsView()
        case .reminders: RemindersSettingsView()
        case .analytics: AnalyticsSettingsView()
        case .about: AboutView()
        case .reportData: ReportDataView()
        case .giftLinks: GiftLinksView()
        case .dealing: DealSettingsView()
        #if os(iOS)
        case .plus: PlusView()
        #endif
        }
    }
}

/// The Settings navigation path, shared by the Settings tab (iOS) and the Settings window (macOS).
@MainActor @Observable final class SettingsNavigation {
    static let shared = SettingsNavigation()
    var path: [SettingsRoute] = []
}
