import SudokuCore

/// One thing Smart Entry may use to prove a digit, as a toggle on its settings page.
enum SmartEntryLogicOption: String, CaseIterable, Identifiable {
    case eliminations, nakedPairs, hiddenPairs, pointingAndClaiming, unnotedSingles

    var id: String { rawValue }
    /// The `@AppStorage` key.
    var key: String { "smartEntryUses." + rawValue }
    /// Smart Entry goes by the player's own markings: what reads the board for them is off until
    /// they turn it on.
    var defaultOn: Bool {
        switch self {
        case .eliminations, .nakedPairs, .hiddenPairs: true
        case .pointingAndClaiming, .unnotedSingles: false
        }
    }
    var logic: SmartEntry.Logic {
        switch self {
        case .eliminations: .eliminations
        case .pointingAndClaiming: .pointingAndClaiming
        case .nakedPairs: .nakedPairs
        case .hiddenPairs: .hiddenPairs
        case .unnotedSingles: .unnotedSingles
        }
    }

    var title: String {
        switch self {
        case .eliminations: "Your crossed-out notes"
        case .pointingAndClaiming: "Pointing and claiming"
        case .nakedPairs: "Naked pairs"
        case .hiddenPairs: "Hidden pairs"
        case .unnotedSingles: "Digits you haven't noted"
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
        case .unnotedSingles:
            "Tapping a digit you haven't noted in a cell enters it when the placed digits leave it nowhere else to go. Off, the first tap notes it and the next one enters it."
        }
    }
}
