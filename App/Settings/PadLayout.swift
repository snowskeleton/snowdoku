import Foundation

/// The pad used without Smart Entry (`EntryStyle`, which turns this and `smartEntry` into the
/// Entry page's one Number pad choice). Kept while Smart Entry is on, and used in drills, which have none.
enum PadLayout: String, CaseIterable, Identifiable {
    /// A pad for values and a pad for notes (`EntryStyle.twoPads`).
    case twoPads
    /// One pad, with a Digits / Notes / Center switch choosing what it enters (`EntryStyle.modeSwitch`).
    case onePad

    /// The layout for players who never picked one: the `@AppStorage("padLayout")`
    /// default. `@AppStorage` writes to UserDefaults only when the player sets the
    /// picker, so a stored value is always the player's own choice and wins over
    /// this; changing it later moves only players who never chose.
    static let standard: PadLayout = .onePad

    var id: String { rawValue }
}
