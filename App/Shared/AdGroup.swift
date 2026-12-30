#if os(iOS)
import Foundation

/// The ad experiment: how many ads this install gets, to learn how many players put up with. A new install
/// draws `standard` or `more` at random, once, and keeps it. Installs from before the experiment are
/// `grandfathered`: the same ads as `standard`, but kept apart in the numbers, since they weren't drawn.
///
/// How to read the results: `Docs/ad-groups.md`.
enum AdGroup: String, CaseIterable {
    case grandfathered, standard, more

    static let key = "adGroup"
    private static let startKey = "adGroupStart"
    /// The groups a new install can land in, equally likely.
    static let drawn: [AdGroup] = [.standard, .more]

    static var current: AdGroup {
        UserDefaults.standard.string(forKey: key).flatMap(AdGroup.init) ?? .grandfathered
    }

    /// Whether this is the first launch ever. Ask before `Prefs.migrate`, which leaves its mark on every
    /// launch since 0.1.
    static func isNewInstall(_ d: UserDefaults = .standard) -> Bool { d.object(forKey: "settingsVersion") == nil }

    /// Settles this install's group, once. While `isOpen` is false (no full-screen ad unit, so `more`
    /// couldn't get its ads) nobody is drawn.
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

    /// The calendar day `day` counts by, as `2026-12-30`; later days sort after earlier ones.
    static func dayKey(now: Date = .now, calendar: Calendar = .current) -> String {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = calendar.timeZone
        let d = c.dateComponents([.year, .month, .day], from: now)
        return String(format: "%04d-%02d-%02d", d.year!, d.month!, d.day!)
    }

    // MARK: What `more` gets, on top of the banner under every puzzle

    /// A banner on Home, Techniques and Statistics.
    var hasBrowseBanners: Bool { self == .more }

    /// A full-screen ad when moving on from a completed puzzle.
    var hasFullScreenAds: Bool { self == .more }
    /// The least time between two of them.
    static let fullScreenGap: TimeInterval = 2 * 60

    func allowsFullScreen(sinceLast: TimeInterval?) -> Bool {
        hasFullScreenAds && (sinceLast.map { $0 >= Self.fullScreenGap } ?? true)
    }
}
#endif
