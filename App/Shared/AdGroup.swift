#if os(iOS)
import Foundation

/// The ad experiment: how many ads this install gets, to learn how many players put up with. A new install
/// draws one of the four groups at random, once, and keeps it. Installs from before the experiment are
/// `grandfathered`: the same ads as `standard`, but kept apart in the numbers, since they weren't drawn.
///
/// Each group adds to the one before it. How to read the results: `Docs/ad-groups.md`.
enum AdGroup: String, CaseIterable {
    case grandfathered, standard, few, lots, tons

    static let key = "adGroup"
    private static let startKey = "adGroupStart"
    /// The groups a new install can land in, equally likely.
    static let drawn: [AdGroup] = [.standard, .few, .lots, .tons]

    static var current: AdGroup {
        UserDefaults.standard.string(forKey: key).flatMap(AdGroup.init) ?? .grandfathered
    }

    /// Whether this is the first launch ever. Ask before `Prefs.migrate`, which leaves its mark on every
    /// launch since 0.1.
    static func isNewInstall(_ d: UserDefaults = .standard) -> Bool { d.object(forKey: "settingsVersion") == nil }

    /// Settles this install's group, once. While `isOpen` is false (no full-screen ad unit, so the bigger
    /// groups couldn't get their ads) nobody is drawn.
    static func assign(isNew: Bool, isOpen: Bool = !FullScreenAds.unitID.isEmpty, in d: UserDefaults = .standard, now: Date = .now) {
        guard d.string(forKey: key) == nil else { return }
        guard isNew && isOpen else { d.set(grandfathered.rawValue, forKey: key); return }
        d.set(drawn.randomElement()!.rawValue, forKey: key)
        d.set(now, forKey: startKey)
    }

    /// Calendar days since the install was drawn; nil for grandfathered ones.
    static func day(in d: UserDefaults = .standard, now: Date = .now, calendar: Calendar = .current) -> Int? {
        guard let start = d.object(forKey: startKey) as? Date else { return nil }
        return calendar.dateComponents([.day], from: calendar.startOfDay(for: start), to: calendar.startOfDay(for: now)).day.map { max(0, $0) }
    }

    // MARK: What each group gets, on top of the banner under every puzzle

    /// A banner on Home, Techniques and Statistics.
    var hasBrowseBanners: Bool { self == .few || self == .lots || self == .tons }

    /// Where a full-screen ad may go.
    enum Moment {
        /// Moving on from a finished puzzle or drill.
        case finished
        /// Leaving a puzzle unfinished.
        case left
    }

    /// The least time between two full-screen ads; nil for none at all.
    var fullScreenGap: TimeInterval? {
        switch self {
        case .grandfathered, .standard, .few: nil
        case .lots: 10 * 60
        case .tons: 2 * 60
        }
    }

    func allowsFullScreen(_ moment: Moment, sinceLast: TimeInterval?) -> Bool {
        guard let gap = fullScreenGap, moment == .finished || self == .tons else { return false }
        return sinceLast.map { $0 >= gap } ?? true
    }
}
#endif
