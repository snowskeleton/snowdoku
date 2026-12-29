import Foundation

/// A one-line tip shown once, the first time it's useful in a game, to players who said in the
/// introduction that they're new or know some sudoku.
enum Tip: String, CaseIterable {
    /// The first note.
    case note
    /// The first digit shown as a mistake.
    case mistake
    /// A long time with nothing entered.
    case stuck

    /// How long without a move counts as stuck.
    static let stuckAfter = Duration.seconds(90)

    private var key: String { "tipSeen.\(rawValue)" }

    func text(smart: Bool) -> String {
        switch self {
        case .note: smart ? "That's a note. Hold to place a digit." : "That's a note. Tap again to remove it."
        case .mistake: "That digit repeats. Tap it again to remove it."
        case .stuck: "Stuck? Tap Hint."
        }
    }

    /// Whether to show it now; then it's never due again.
    func take(in defaults: UserDefaults = .standard) -> Bool {
        guard isDue(in: defaults) else { return false }
        defaults.set(true, forKey: key)
        return true
    }

    func isDue(in defaults: UserDefaults = .standard) -> Bool {
        guard let level = OnboardingLevel.current(in: defaults), level != .expert else { return false }
        return !defaults.bool(forKey: key)
    }

    /// The tip the board calls for after a move, if any. Drills and tutorials have cards of their own, and
    /// a hint or the guide is already helping.
    @MainActor static func due(for game: Game, mistakes: MistakeMode = Prefs.mistakeMode) -> Tip? {
        guard allowed(in: game) else { return nil }
        if mistakes == .conflicts, !game.shownConflicts.isEmpty { return .mistake }
        if !game.journal.justNoted.isEmpty { return .note }
        return nil
    }

    @MainActor static func allowed(in game: Game) -> Bool {
        game.drill == nil && !game.isOnboarding && !game.guided && game.hint == nil && !game.isComplete && !game.autoCompleting
    }
}
