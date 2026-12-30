import Foundation

/// How much sudoku a new player says they know: the first question the app asks. It decides what the
/// introduction teaches, Home's Start tile and whether tips show.
enum OnboardingLevel: String, CaseIterable, Identifiable {
    case new, familiar, expert

    private static let key = "onboardingLevel"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .new: "I'm new to Sudoku"
        case .familiar: "I know some Sudoku"
        case .expert: "I am very good at Sudoku"
        }
    }

    /// The player's answer, nil for players from before the question.
    static func current(in defaults: UserDefaults = .standard) -> OnboardingLevel? {
        defaults.string(forKey: key).flatMap(OnboardingLevel.init)
    }

    func save(in defaults: UserDefaults = .standard) { defaults.set(rawValue, forKey: Self.key) }
}
