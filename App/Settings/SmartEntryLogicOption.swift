import SudokuCore

/// One thing Smart Entry may use to prove a digit, as a toggle on its settings page.
enum SmartEntryLogicOption: String, CaseIterable, Identifiable {
    case eliminations, pointingAndClaiming, nakedPairs, hiddenPairs

    var id: String { rawValue }
    /// The `@AppStorage` key. Every option defaults to on.
    var key: String { "smartEntryUses." + rawValue }

    var title: String {
        switch self {
        case .eliminations: "Your crossed-out notes"
        case .pointingAndClaiming: "Pointing and claiming"
        case .nakedPairs: "Naked pairs"
        case .hiddenPairs: "Hidden pairs"
        }
    }

    var detail: String {
        switch self {
        case .eliminations:
            "For a digit you've noted, the notes you took out count as ruled out."
        case .pointingAndClaiming:
            "A box's only spots for a digit in one row or column rule it out of the rest of that line, and the other way round, once you've noted the digit in just those spots."
        case .nakedPairs:
            "Two cells in a row, column or box that can only hold the same two digits rule both out of the rest of it, once you've noted just those two digits in both cells."
        case .hiddenPairs:
            "Two digits that can only go in the same two cells of a row, column or box rule every other digit out of those cells, once you've noted both digits in those cells and nowhere else there."
        }
    }
}
