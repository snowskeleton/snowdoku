import Foundation

/// How the digit keys enter digits and notes: the one choice behind the control panel's keys
/// (Settings → Entry → Number pad).
///
/// Stored as two keys. `smartEntry` is the one Play style presets set; `padLayout` is the style
/// used without Smart Entry, kept while Smart Entry is on, so turning it off (by a preset, or in a
/// drill, which has none) lands on the player's own choice.
enum EntryStyle: String, CaseIterable, Identifiable {
    /// One set of digits. A tap adds a note; Smart Entry places a digit once it's the only one left.
    case smart
    /// One set of digits, plus Digits / Notes (/ Center) keys choosing what they enter.
    case modeSwitch
    /// A pad for digits and a pad for notes.
    case twoPads

    init(smartEntry: Bool, layout: PadLayout) {
        self = smartEntry ? .smart : layout == .onePad ? .modeSwitch : .twoPads
    }

    var id: String { rawValue }

    var label: String {
        switch self {
        case .smart: "Smart Entry"
        case .modeSwitch: "Mode switch"
        case .twoPads: "Two pads"
        }
    }

    /// The stored keys for this style: Smart Entry on (the layout kept), or off with its layout.
    var smartEntry: Bool { self == .smart }
    func layout(keeping current: PadLayout) -> PadLayout {
        switch self {
        case .smart: current
        case .modeSwitch: .onePad
        case .twoPads: .twoPads
        }
    }
}
