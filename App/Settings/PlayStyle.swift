import Foundation

/// A preset for the settings that decide how much the board helps: Settings → Play style. Picking
/// one sets those settings; which one is current is never stored, only worked out from the
/// settings (`current(in:)`), so after any change of the player's own it reads Custom.
///
/// Pad layout, the timer and the pointer settings are matters of taste, not help, and no preset
/// touches them.
enum PlayStyle: String, CaseIterable, Identifiable {
    case pencilAndPaper, classic, smart

    var id: String { rawValue }

    var label: String {
        switch self {
        case .pencilAndPaper: "Pencil and Paper"
        case .classic: "Classic"
        case .smart: "Smart"
        }
    }

    var summary: String {
        switch self {
        case .pencilAndPaper:
            "No help from the board: no highlighting, no mistakes shown, and notes stay until you take them out."
        case .classic:
            "Highlighting, rule conflicts in red, and notes cleared when you place a digit. The pad switches between digits and notes."
        case .smart:
            "Everything in Classic, plus Smart Entry: stay in notes, and a digit your notes prove goes in as a digit."
        }
    }

    /// A setting's value: the settings presets cover are booleans and enum raw values.
    enum Value: Hashable, Sendable {
        case bool(Bool)
        case string(String)
    }

    /// One setting a preset sets, with its value in each preset.
    struct Setting: Sendable {
        let key: String
        let values: [PlayStyle: Value]
        /// Smart is the app's default, so its value is also what an unset key means (the
        /// `@AppStorage` defaults agree).
        var standard: Value { values[.smart]! }

        static func bool(_ key: String, _ pencil: Bool, _ classic: Bool, _ smart: Bool) -> Setting {
            Setting(key: key, values: [.pencilAndPaper: .bool(pencil), .classic: .bool(classic), .smart: .bool(smart)])
        }
        static func string(_ key: String, _ pencil: String, _ classic: String, _ smart: String) -> Setting {
            Setting(key: key, values: [.pencilAndPaper: .string(pencil), .classic: .string(classic), .smart: .string(smart)])
        }
    }

    /// Every setting a preset sets: Pencil and Paper, Classic, Smart.
    static let table: [Setting] = {
        let manual = NoteNotation.manual.rawValue, auto = NoteNotation.auto.rawValue
        let off = MistakeMode.off.rawValue, conflicts = MistakeMode.conflicts.rawValue
        var t: [Setting] = [
            .bool("smartEntry", false, false, true),
            .string("noteNotation", manual, manual, auto),
            .bool("autoRemoveNotes", false, true, true),
            .bool("smartEntrySkipsClashes", false, false, true),
            .bool("protectValues", false, true, true),
            .bool("reenterUndoes", false, true, true),
            .bool("highlightPeers", false, true, true),
            .bool("highlightSame", false, true, true),
            .bool("highlightNotes", false, true, true),
            .string("mistakeMode", off, conflicts, conflicts),
            .bool("showNoteMistakes", false, true, true),
            .bool("delayMistakes", false, true, true),
            .bool("autoComplete", false, true, true),
        ]
        // What Smart Entry may use: all of it in every preset, to change from there.
        for option in SmartEntryLogicOption.allCases { t.append(.bool(option.key, true, true, true)) }
        return t
    }()

    /// The preset the settings match, or nil (Custom).
    static func current(in defaults: UserDefaults = .standard) -> PlayStyle? {
        allCases.first { style in table.allSatisfy { value(of: $0, in: defaults) == $0.values[style] } }
    }

    /// Sets every setting the preset covers. A value equal to the app's default clears the key
    /// instead, so it stays a default: a later change to that default still reaches the player.
    func apply(to defaults: UserDefaults = .standard) {
        for setting in Self.table {
            let want = setting.values[self]!
            if want == setting.standard {
                defaults.removeObject(forKey: setting.key)
                // A registered or launch-argument value (UI tests) can still differ from the default.
                if Self.value(of: setting, in: defaults) == want { continue }
            }
            switch want {
            case .bool(let b): defaults.set(b, forKey: setting.key)
            case .string(let s): defaults.set(s, forKey: setting.key)
            }
        }
    }

    /// A setting's value as the app reads it. Booleans go through `bool(forKey:)`, since launch
    /// arguments arrive as "YES" / "NO" strings.
    private static func value(of setting: Setting, in defaults: UserDefaults) -> Value {
        guard defaults.object(forKey: setting.key) != nil else { return setting.standard }
        switch setting.standard {
        case .bool: return .bool(defaults.bool(forKey: setting.key))
        case .string: return defaults.string(forKey: setting.key).map(Value.string) ?? setting.standard
        }
    }
}
