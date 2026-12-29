import Foundation

/// Whether the introduction has been finished. It's the app's first screen until then: there's no way
/// past it but through it. Settings → About shows it again by clearing the key.
enum Onboarding {
    static let doneKey = "onboardingDone"

    /// DEBUG builds skip it under UI tests and the launch arguments that open a screen or a game.
    static let isSkipped: Bool = {
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-onboarding") { return false }
        if ProcessInfo.processInfo.environment["SNOWDOKU_SKIP_INTRO"] != nil { return true }
        let screens: Set = ["-demo", "-puzzle", "-drill", "-campaign", "-campaignPath", "-freePlay", "-home", "-lesson", "-technique",
                            "-techniquesTab", "-statsTab", "-whatsNew", "-smartEntryPage", "-plusPage", "-settingsPage", "-dumpLessons", "-replay",
                            "-importPage", "-importImage"]
        return args.contains(where: screens.contains)
        #else
        return false
        #endif
    }()

    #if DEBUG
    /// `-onboarding [level [step]]`: show it even if finished, optionally from a step of a level
    /// (`new 3`, `familiar help`, `expert`).
    static func applyDebugArguments() {
        if ProcessInfo.processInfo.arguments.contains("-onboarding") { UserDefaults.standard.removeObject(forKey: doneKey) }
    }
    #endif
}
