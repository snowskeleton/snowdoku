/// Families of techniques, for browsing. The grouping and order follow HoDoKu's technique pages,
/// except that Sue de Coq sits with the almost locked sets (it is two of them) rather than in a
/// one-item "Miscellaneous".
public enum TechniqueCategory: Int, CaseIterable, Codable, Sendable {
    case singles, intersections, subsets, basicFish, finnedFish, complexFish, singleDigitPatterns,
         uniqueness, wings, coloring, chains, almostLockedSets, lastResort

    public var name: String {
        switch self {
        case .singles: "Singles"
        case .intersections: "Intersections"
        case .subsets: "Subsets"
        case .basicFish: "Basic Fish"
        case .finnedFish: "Finned & Sashimi Fish"
        case .complexFish: "Complex Fish"
        case .singleDigitPatterns: "Single-Digit Patterns"
        case .uniqueness: "Uniqueness"
        case .wings: "Wings"
        case .coloring: "Coloring"
        case .chains: "Chains & Loops"
        case .almostLockedSets: "Almost Locked Sets"
        case .lastResort: "Last Resort"
        }
    }

    /// One sentence on what the family has in common.
    public var summary: String {
        switch self {
        case .singles: "A cell or spot with only one choice left."
        case .intersections: "Where a box meets a row or column, a digit stuck in the overlap clears the rest."
        case .subsets: "Some cells that share just as many digits. Those digits can't go elsewhere."
        case .basicFish: "One digit in the same columns across several rows, or the other way round."
        case .finnedFish: "Fish with a few extra notes in one box."
        case .complexFish: "Fish that mix rows, columns and boxes."
        case .singleDigitPatterns: "Short chains of strong links on one digit."
        case .uniqueness: "Moves that work because the puzzle has one answer."
        case .wings: "A few cells with two or three notes that force a digit into one end."
        case .coloring: "Color a digit's strong links in two colors."
        case .chains: "Strong and weak links across cells and digits."
        case .almostLockedSets: "Groups of cells with one digit too many, linked so one must lock."
        case .lastResort: "Try a note and follow where it leads."
        }
    }
}

extension Technique {
    /// Places a digit by scanning alone, whatever its tier (the Pair Singles are Easy): practiced without notes.
    public var isSingle: Bool { category == .singles }

    public var category: TechniqueCategory {
        switch self {
        case .fullHouse, .hiddenSingleBox, .hiddenSingleLine, .nakedSingle, .pairSingleBox, .pairSingleLine: .singles
        case .pointing, .claiming, .lockedPair, .lockedTriple: .intersections
        case .nakedPair, .hiddenPair, .nakedTriple, .hiddenTriple, .nakedQuad, .hiddenQuad: .subsets
        case .xWing, .swordfish, .jellyfish: .basicFish
        case .finnedXWing, .sashimiXWing, .finnedSwordfish, .sashimiSwordfish, .finnedJellyfish, .sashimiJellyfish: .finnedFish
        case .frankenFish, .mutantFish: .complexFish
        case .skyscraper, .twoStringKite, .turbotFish, .emptyRectangle: .singleDigitPatterns
        case .uniqueRectangle1, .uniqueRectangle2, .uniqueRectangle3, .uniqueRectangle4, .uniqueRectangle5, .uniqueRectangle6,
             .hiddenRectangle, .avoidableRectangle, .avoidableRectangle2, .bugPlusOne, .uniqueRectangleMissing: .uniqueness
        case .xyWing, .xyzWing, .wWing, .wxyzWing: .wings
        case .simpleColoring, .colorWrap, .multiColoring: .coloring
        case .remotePair, .xChain, .xyChain, .niceLoop, .discontinuousNiceLoop, .aic, .groupedAIC: .chains
        case .sueDeCoq, .alsXZ, .alsXYWing, .alsChain, .deathBlossom: .almostLockedSets
        case .krakenFish, .cellForcingChain, .unitForcingChain, .forcingContradiction, .forcingNet, .bruteForce: .lastResort
        }
    }
}
