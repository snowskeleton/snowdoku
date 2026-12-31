import Foundation
import Observation
import SudokuCore

/// User preferences read by the model (views use @AppStorage with the same keys).
enum Prefs {
    /// `bool(forKey:)` also reads "YES" / "NO" launch arguments, which arrive as strings.
    static func bool(_ key: String, _ def: Bool) -> Bool {
        UserDefaults.standard.object(forKey: key) == nil ? def : UserDefaults.standard.bool(forKey: key)
    }
    static var autoRemoveNotes: Bool { bool("autoRemoveNotes", true) }
    static var autoComplete: Bool { bool("autoComplete", true) }
    static var autoCompleteThreshold: Int { UserDefaults.standard.object(forKey: "autoCompleteThreshold") as? Int ?? 15 }
    /// Shift-click on a cell enters the armed digit as a note, even when the big digit is armed.
    static var shiftClickNotes: Bool { bool("shiftClickNotes", true) }
    /// Touch: with a digit armed, a tap near a cell's edge leans toward the neighbour whose notes
    /// fit (`TapTargeting`). Read by `BoardView` through `@AppStorage`.
    static var adaptiveTaps: Bool { bool("adaptiveTaps", true) }
    /// The note kind for the notes pad, Shift and Fill.
    static var solvingMethod: SolvingMethod { SolvingMethod(rawValue: UserDefaults.standard.string(forKey: "solvingMethod") ?? "") ?? .standard }
    static var noteNotation: NoteNotation { NoteNotation(rawValue: UserDefaults.standard.string(forKey: "noteNotation") ?? "") ?? .standard }
    /// A value can't be typed over another value; the player clears the cell first.
    static var protectValues: Bool { bool("protectValues", true) }
    /// A wrong digit that breaks no rule isn't shown or counted until the player's next move.
    static var delayMistakes: Bool { bool("delayMistakes", true) }
    /// Entering the digit just placed again undoes the placement (notes come back) instead of erasing it.
    static var reenterUndoes: Bool { bool("reenterUndoes", true) }
    /// A note toggle that leaves the player's notes forcing a digit enters it (`SmartEntry`).
    static var smartEntry: Bool { bool("smartEntry", true) }
    /// What Smart Entry may use to prove a digit, beyond the placed digits (Smart Entry's page).
    static var smartEntryLogic: SmartEntry.Logic {
        var logic: SmartEntry.Logic = []
        if bool(SmartEntryLogicOption.eliminations.key, true) { logic.insert(.eliminations) }
        if bool(SmartEntryLogicOption.pointingAndClaiming.key, true) { logic.insert(.pointingAndClaiming) }
        if bool(SmartEntryLogicOption.nakedPairs.key, true) { logic.insert(.nakedPairs) }
        if bool(SmartEntryLogicOption.hiddenPairs.key, true) { logic.insert(.hiddenPairs) }
        return logic
    }
    /// Dragging across cells notes the armed digit in each, or selects them with none armed. Off,
    /// a drag is a tap on the cell it started on.
    static var dragNotes: Bool { bool("dragNotes", true) }
    /// A drag or multi-selection adding a note skips the cells where the digit is already placed
    /// among their peers (`BoardRules.Settings.skipClashingNotes`). The key predates its leaving
    /// Smart Entry's page.
    static var smartEntrySkipsClashes: Bool { bool("smartEntrySkipsClashes", true) }
    /// Notes whose digit is already placed in their row, column or box are drawn red (Mistakes).
    static var showNoteMistakes: Bool { bool("showNoteMistakes", true) }
    /// Milliseconds between a new game's givens as they arrive (`Deal`). Also a launch argument, `-dealInterval 200`.
    static var dealInterval: Double {
        guard UserDefaults.standard.object(forKey: Deal.intervalKey) != nil else { return Deal.defaultInterval }
        return min(max(UserDefaults.standard.double(forKey: Deal.intervalKey), Deal.intervals.lowerBound), Deal.intervals.upperBound)
    }
    static var padLayout: PadLayout { PadLayout(rawValue: UserDefaults.standard.string(forKey: "padLayout") ?? "") ?? .standard }
    static var mistakeMode: MistakeMode { MistakeMode(rawValue: UserDefaults.standard.string(forKey: "mistakeMode") ?? "") ?? .conflicts }

    /// One-time resets of saved settings, for defaults we change on purpose for everyone
    /// (beta only). Each step runs once per install; `settingsVersion` records the last one run.
    /// Outside these steps a stored setting is the player's own pick and is never touched.
    static func migrate(_ defaults: UserDefaults = .standard) {
        let version = defaults.integer(forKey: "settingsVersion")
        // 1: Auto note style (the new default) for everyone, whatever they had picked.
        // Clearing the key, not writing "auto", keeps it a default rather than a pick.
        if version < 1 { defaults.removeObject(forKey: "noteNotation") }
        // 2: "Fill in earned digits" became Smart Entry; carry a player's pick over to the new key.
        if version < 2, let old = defaults.object(forKey: "fillEarnedDigits") {
            defaults.set(old, forKey: "smartEntry")
            defaults.removeObject(forKey: "fillEarnedDigits")
        }
        // 4: only new installs get the introduction. Players from before it saw the Smart Entry one, or
        // have played.
        if version < 4 {
            if defaults.bool(forKey: "smartEntryIntroSeen") || defaults.data(forKey: "lastActivity") != nil {
                defaults.set(true, forKey: Onboarding.doneKey)
            }
            defaults.removeObject(forKey: "smartEntryIntroSeen")
        }
        defaults.set(4, forKey: "settingsVersion")
    }
}
