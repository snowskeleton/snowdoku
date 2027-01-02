/// Difficulty tiers, the headline names. Each tier is split into numbered levels (`Level`). A
/// puzzle's tier is its level's tier, bumped up one tier when the whole solve is unusually long for
/// that tier (see `maxScore`).
public enum Difficulty: Int, Comparable, CaseIterable, Codable, Sendable {
    case beginner = 1, easy, medium, hard, expert, master, impossible

    public static func < (a: Difficulty, b: Difficulty) -> Bool { a.rawValue < b.rawValue }

    public var name: String {
        switch self {
        case .beginner: "Beginner"
        case .easy: "Easy"
        case .medium: "Medium"
        case .hard: "Hard"
        case .expert: "Expert"
        case .master: "Master"
        case .impossible: "Impossible"
        }
    }

    /// "a hard", "an easy": for a sentence.
    var article: String { ([.easy, .expert, .impossible].contains(self) ? "an " : "a ") + name.lowercased() }

    /// The largest total solve score (`Rating.totalScore`) a puzzle can have and still sit at this
    /// tier; above it, the puzzle is rated one tier harder. Set near the 98th percentile of random
    /// puzzles at each tier, around the median of the next tier, so a long, grinding solve
    /// counts as harder even when no single step is. Master is never bumped: Impossible means
    /// forcing chains. Re-tuned for the Snyder solve order (Pair Singles, naked singles last) on
    /// 10,500 random puzzles, so each tier bumps the same share of them as before; Easy again on
    /// 20,000 when it lost the triples and took in Pair Singles (2%, as before).
    public var maxScore: Int? {
        switch self {
        case .beginner: 500
        case .easy: 650
        case .medium: 1100
        case .hard: 1625
        case .expert: 3225
        case .master, .impossible: nil
        }
    }

    /// How many givens the tier's puzzles start with: fewer the harder the tier. A look and a pace,
    /// never part of the rating: techniques alone decide a puzzle's level (`Generator.fitGivens`
    /// gets a puzzle into the range without moving it).
    public var givens: ClosedRange<Int> {
        switch self {
        case .beginner: 34...38
        case .easy: 31...34
        case .medium: 28...31
        case .hard: 26...28
        case .expert: 24...26
        case .master: 22...24
        case .impossible: 21...23
        }
    }
}

/// Every solving technique the engine knows. Raw values are stable identifiers (used in puzzle banks).
public enum Technique: String, CaseIterable, Codable, Sendable {
    // Singles
    case fullHouse, hiddenSingleBox, hiddenSingleLine, nakedSingle
    // Snyder: hidden singles found with box marks
    case pairSingleBox, pairSingleLine
    // Intersections & subsets
    case pointing, claiming
    case lockedPair, lockedTriple, nakedPair, hiddenPair, nakedTriple, hiddenTriple, nakedQuad, hiddenQuad
    // Fish
    case xWing, swordfish, jellyfish
    case finnedXWing, sashimiXWing, finnedSwordfish, sashimiSwordfish, finnedJellyfish, sashimiJellyfish
    // Single-digit patterns
    case skyscraper, twoStringKite, turbotFish, emptyRectangle
    // Wings
    case xyWing, xyzWing, wWing, wxyzWing
    // Uniqueness
    case uniqueRectangle1, uniqueRectangle2, uniqueRectangle3, uniqueRectangle4, uniqueRectangle5, uniqueRectangle6
    case hiddenRectangle, avoidableRectangle, avoidableRectangle2, bugPlusOne, uniqueRectangleMissing
    // Coloring
    case simpleColoring, colorWrap, multiColoring
    // Chains
    case remotePair, xChain, xyChain, niceLoop, discontinuousNiceLoop, aic, groupedAIC
    // Exotic fish
    case frankenFish, mutantFish, krakenFish
    // Almost locked sets
    case sueDeCoq, alsXZ, alsXYWing, alsChain, deathBlossom
    // Forcing
    case cellForcingChain, unitForcingChain, forcingContradiction, forcingNet
    // Last resort
    case bruteForce

    public var name: String {
        switch self {
        case .fullHouse: "Full House"
        case .hiddenSingleBox: "Hidden Single (Box)"
        case .hiddenSingleLine: "Hidden Single (Line)"
        case .nakedSingle: "Naked Single"
        case .pairSingleBox: "Pair Single (Box)"
        case .pairSingleLine: "Pair Single (Line)"
        case .pointing: "Pointing"
        case .claiming: "Claiming"
        case .lockedPair: "Locked Pair"
        case .lockedTriple: "Locked Triple"
        case .nakedPair: "Naked Pair"
        case .hiddenPair: "Hidden Pair"
        case .nakedTriple: "Naked Triple"
        case .hiddenTriple: "Hidden Triple"
        case .nakedQuad: "Naked Quad"
        case .hiddenQuad: "Hidden Quad"
        case .xWing: "X-Wing"
        case .swordfish: "Swordfish"
        case .jellyfish: "Jellyfish"
        case .finnedXWing: "Finned X-Wing"
        case .sashimiXWing: "Sashimi X-Wing"
        case .finnedSwordfish: "Finned Swordfish"
        case .sashimiSwordfish: "Sashimi Swordfish"
        case .finnedJellyfish: "Finned Jellyfish"
        case .sashimiJellyfish: "Sashimi Jellyfish"
        case .skyscraper: "Skyscraper"
        case .twoStringKite: "2-String Kite"
        case .turbotFish: "Turbot Fish"
        case .emptyRectangle: "Empty Rectangle"
        case .xyWing: "XY-Wing"
        case .xyzWing: "XYZ-Wing"
        case .wWing: "W-Wing"
        case .wxyzWing: "WXYZ-Wing"
        case .uniqueRectangle1: "Unique Rectangle Type 1"
        case .uniqueRectangle2: "Unique Rectangle Type 2"
        case .uniqueRectangle3: "Unique Rectangle Type 3"
        case .uniqueRectangle4: "Unique Rectangle Type 4"
        case .uniqueRectangle5: "Unique Rectangle Type 5"
        case .uniqueRectangle6: "Unique Rectangle Type 6"
        case .hiddenRectangle: "Hidden Rectangle"
        case .uniqueRectangleMissing: "Unique Rectangle (Missing Candidate)"
        case .avoidableRectangle: "Avoidable Rectangle Type 1"
        case .avoidableRectangle2: "Avoidable Rectangle Type 2"
        case .bugPlusOne: "BUG+1"
        case .simpleColoring: "Simple Coloring Trap"
        case .colorWrap: "Simple Coloring Wrap"
        case .multiColoring: "Multi-Coloring"
        case .remotePair: "Remote Pair"
        case .xChain: "X-Chain"
        case .xyChain: "XY-Chain"
        case .niceLoop: "Continuous Nice Loop"
        case .discontinuousNiceLoop: "Discontinuous Nice Loop"
        case .aic: "Alternating Inference Chain"
        case .frankenFish: "Franken Fish"
        case .mutantFish: "Mutant Fish"
        case .krakenFish: "Kraken Fish"
        case .groupedAIC: "Grouped AIC"
        case .sueDeCoq: "Sue de Coq"
        case .alsXZ: "ALS-XZ"
        case .alsXYWing: "ALS-XY-Wing"
        case .alsChain: "ALS Chain"
        case .deathBlossom: "Death Blossom"
        case .cellForcingChain: "Cell Forcing Chain"
        case .unitForcingChain: "Unit Forcing Chain"
        case .forcingContradiction: "Forcing Chain Contradiction"
        case .forcingNet: "Forcing Net"
        case .bruteForce: "Trial and Error"
        }
    }

    /// What one use of the technique adds to a puzzle's total score (`Rating.totalScore`), which
    /// bumps a long solve up a tier (`Difficulty.maxScore`). It no longer orders the solver
    /// (`HumanSolver.allStrategies` has its own order) or sets the tier (`level` does).
    public var score: Int {
        switch self {
        case .fullHouse: 4
        case .hiddenSingleBox: 8
        case .hiddenSingleLine: 12
        case .nakedSingle: 6
        case .pairSingleBox: 15
        case .pairSingleLine: 20
        case .pointing: 30
        case .claiming: 35
        case .lockedPair: 37
        case .nakedPair: 40
        case .lockedTriple: 45
        case .hiddenPair: 50
        case .nakedTriple: 60
        case .hiddenTriple: 70
        case .bugPlusOne: 100
        case .uniqueRectangle1: 100
        case .xWing: 110
        case .skyscraper: 120
        case .twoStringKite: 125
        case .uniqueRectangle2: 101
        case .nakedQuad: 135
        case .hiddenQuad: 140
        case .uniqueRectangle4: 102
        case .xyWing: 150
        case .emptyRectangle: 155
        case .turbotFish: 118
        case .swordfish: 165
        case .xyzWing: 170
        case .wWing: 175
        case .uniqueRectangleMissing: 180
        case .uniqueRectangle3: 105
        case .hiddenRectangle: 106
        case .avoidableRectangle: 107
        case .avoidableRectangle2: 108
        case .uniqueRectangle5: 103
        case .uniqueRectangle6: 104
        case .simpleColoring: 190
        case .colorWrap: 192
        case .finnedXWing: 109
        case .sashimiXWing: 128
        case .remotePair: 105
        case .jellyfish: 168
        case .finnedSwordfish: 230
        case .sashimiSwordfish: 235
        case .multiColoring: 196
        case .xChain: 250
        case .wxyzWing: 255
        case .finnedJellyfish: 260
        case .sashimiJellyfish: 265
        case .xyChain: 270
        case .niceLoop: 285
        case .discontinuousNiceLoop: 300
        case .aic: 300
        case .frankenFish: 340
        case .mutantFish: 420
        case .krakenFish: 450
        case .sueDeCoq: 310
        case .alsXZ: 320
        case .groupedAIC: 330
        case .alsXYWing: 360
        case .alsChain: 380
        case .deathBlossom: 400
        case .cellForcingChain: 500
        case .unitForcingChain: 520
        case .forcingContradiction: 550
        case .forcingNet: 600
        case .bruteForce: 1000
        }
    }

    /// The tier of the technique's level.
    public var difficulty: Difficulty { level.tier }
}

extension Technique {

    /// The alternating inference chains (`ChainStrategy`), whose steps cost more the longer they are
    /// (`Step.score`).
    public var isChain: Bool {
        switch self {
        case .xChain, .xyChain, .niceLoop, .discontinuousNiceLoop, .aic, .groupedAIC: true
        default: false
        }
    }

    /// Whether the technique relies on the puzzle having a unique solution.
    public var assumesUniqueness: Bool {
        switch self {
        case .uniqueRectangle1, .uniqueRectangle2, .uniqueRectangle3, .uniqueRectangle4, .uniqueRectangle5, .uniqueRectangle6,
             .hiddenRectangle, .avoidableRectangle, .avoidableRectangle2, .bugPlusOne, .uniqueRectangleMissing: true
        default: false
        }
    }

    /// One-sentence teaching summary of the idea behind the technique.
    public var summary: String {
        switch self {
        case .fullHouse: "A row, column or box with one empty cell gets the missing digit."
        case .hiddenSingleBox: "A digit that fits in only one cell of a box."
        case .hiddenSingleLine: "A digit that fits in only one cell of a row or column."
        case .nakedSingle: "A cell where only one digit fits."
        case .pairSingleBox: "A digit's pair in one box blocks its line in the other boxes. When that leaves the digit one spot in a box, it goes there."
        case .pairSingleLine: "Pairs in boxes block cells of a row or column. When that leaves a digit one spot in the line, it goes there."
        case .pointing: "A digit stuck in one row or column of a box can't go elsewhere in that line."
        case .claiming: "A digit stuck in one box of a row or column can't go elsewhere in that box."
        case .lockedPair: "A naked pair in a box and a line at once. Clear both digits from both."
        case .lockedTriple: "A naked triple in a box and a line at once. Clear its digits from both."
        case .nakedPair: "Two cells with the same two notes. Those digits can't go elsewhere in the row, column or box."
        case .hiddenPair: "Two digits that fit only in the same two cells. Other notes there can go."
        case .nakedTriple: "Three cells that share just three digits."
        case .hiddenTriple: "Three digits that fit only in the same three cells."
        case .nakedQuad: "Four cells that share just four digits."
        case .hiddenQuad: "Four digits that fit only in the same four cells."
        case .xWing: "A digit in the same two columns in two rows. It goes from the rest of those columns. Works with rows and columns swapped too."
        case .swordfish: "An X-Wing with three rows and three columns."
        case .jellyfish: "An X-Wing with four rows and four columns."
        case .finnedXWing, .finnedSwordfish, .finnedJellyfish: "A fish with extra notes (fins) in one box. Only cells that also see the fins lose the digit."
        case .sashimiXWing, .sashimiSwordfish, .sashimiJellyfish: "A finned fish with a corner missing. The fin stands in for the missing corner."
        case .skyscraper: "Two strong links on one digit that share one end line. Cells that see both free ends lose the digit."
        case .twoStringKite: "A strong link in a row and one in a column, joined in a box."
        case .turbotFish: "Strong link, weak link, strong link, all on one digit."
        case .emptyRectangle: "In a box, a digit's notes all sit on one row and one column. With a strong link outside the box, that removes the digit from one cell."
        case .xyWing: "A two-note cell XY sees cells XZ and YZ. Cells that see both lose Z."
        case .xyzWing: "Like an XY-Wing, but the middle cell has Z too. Targets must see the middle cell as well."
        case .wWing: "Two cells with the same two notes, joined by a strong link on one of them."
        case .wxyzWing: "Four cells with four digits. Only one digit has cells that don't all see each other."
        case .uniqueRectangle1: "Three corners of a rectangle hold the same pair, so the fourth can't be either digit."
        case .uniqueRectangle2: "Two corners share one extra note. One of those corners must be that digit."
        case .uniqueRectangle3: "The extra notes of a rectangle act as one cell in a naked pair or triple."
        case .uniqueRectangle4: "One rectangle digit must go in one of the two corners with extras, so the other digit leaves both."
        case .uniqueRectangle5: "Several corners share one extra note. One of those corners must be that digit."
        case .uniqueRectangle6: "A rectangle digit forms an X-Wing on its corners, so it sits on the two-note diagonal."
        case .avoidableRectangle2: "Two corners you solved and two open ones. An open corner must take its extra digit."
        case .avoidableRectangle: "Three corners you solved. The fourth can't finish the swappable rectangle."
        case .hiddenRectangle: "Strong links around a rectangle force one corner to break the pattern."
        case .uniqueRectangleMissing: "A rectangle still counts when a corner lost one of its two digits earlier."
        case .bugPlusOne: "Every cell but one has two notes. The extra note in that cell is the answer."
        case .simpleColoring: "Color a digit's strong links in two colors. One color is right, so a cell seeing both loses the digit."
        case .colorWrap: "Color a digit's strong links in two colors. If one color sees itself, that color is wrong."
        case .multiColoring: "Two colored chains on one digit work together."
        case .remotePair: "A chain of cells with the same two notes, colored two ways. Cells seeing both colors lose both digits."
        case .xChain: "A chain of strong and weak links on one digit."
        case .xyChain: "A chain of two-note cells. Cells that see both ends lose the end digit."
        case .discontinuousNiceLoop: "A loop that starts and ends in one cell, and rules notes in or out there."
        case .niceLoop: "A chain that loops back on itself. Each weak link in it turns strong."
        case .frankenFish: "A fish that uses boxes as well as rows or columns."
        case .mutantFish: "A fish that mixes rows, columns and boxes freely."
        case .krakenFish: "A fish with fins, where every fin still removes the target."
        case .aic: "A chain of strong and weak links across digits and cells."
        case .groupedAIC: "A chain that can use groups of cells as links."
        case .sueDeCoq: "Where a box meets a line, plus cells in each, two locked sets form."
        case .alsXZ: "Two almost locked sets joined by a shared digit."
        case .alsXYWing: "Three almost locked sets in an XY-Wing shape."
        case .alsChain: "A chain of almost locked sets."
        case .deathBlossom: "Each note in one cell locks a set around it."
        case .cellForcingChain: "Every note in one cell leads to the same result."
        case .unitForcingChain: "Every spot for a digit in a row, column or box leads to the same result."
        case .forcingContradiction: "Trying a note leads to a clash, so the note is wrong. Or the other way round."
        case .forcingNet: "A forcing chain where some steps need several facts at once."
        case .bruteForce: "No technique works here, so the answer is shown."
        }
    }
}
