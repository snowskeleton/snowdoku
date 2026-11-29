import Foundation

/// How the digit pads are laid out.
enum PadLayout: String, CaseIterable, Identifiable {
    /// A pad for values and a pad for notes, side by side.
    case twoPads
    /// One pad, with a Digits / Notes / Center switch choosing what it enters.
    case onePad

    /// The layout for players who never picked one: the `@AppStorage("padLayout")`
    /// default. `@AppStorage` writes to UserDefaults only when the player sets the
    /// picker, so a stored value is always the player's own choice and wins over
    /// this; changing it later moves only players who never chose.
    static let standard: PadLayout = .onePad

    var id: String { rawValue }
    var label: String {
        switch self {
        case .twoPads: "Two pads"
        case .onePad: "One pad with a Notes switch"
        }
    }
}
