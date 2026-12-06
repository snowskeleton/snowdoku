import SudokuCore

/// One thing Smart Entry may use to prove a digit, as a toggle on its settings page.
enum SmartEntryLogicOption: String, CaseIterable, Identifiable {
    case eliminations, pointingAndClaiming, nakedPairs, hiddenPairs

    var id: String { rawValue }
    /// The `@AppStorage` key. Every option defaults to on.
    var key: String { "smartEntryUses." + rawValue }

    var title: String {
        switch self {
        case .eliminations: "Notes you removed"
        case .pointingAndClaiming: "Pointing and claiming"
        case .nakedPairs: "Naked pairs"
        case .hiddenPairs: "Hidden pairs"
        }
    }

    var detail: String {
        switch self {
        case .eliminations:
            "A note you took out counts as ruled out."
        case .pointingAndClaiming:
            "A digit stuck in one line of a box is ruled out of the rest of that line. Your notes must show the digit's spots in the box."
        case .nakedPairs:
            "Two cells with the same two notes rule those digits out of the rest of the row, column or box."
        case .hiddenPairs:
            "Two digits that fit only in the same two cells rule out every other digit in those cells. Your notes must show the pair."
        }
    }
}
