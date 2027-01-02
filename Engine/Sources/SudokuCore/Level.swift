/// Levels inside the headline tiers. Each adds techniques to everything below it, in the order a
/// player should learn them. A puzzle's level is the smallest level whose
/// techniques solve it (`Rating.techniqueLevel`), bumped to the next tier's first level when the
/// solve is unusually long (`Rating.level`).
///
/// Triples sit at the top of Medium, above the fish and rectangles other programs rate harder: they are
/// hard to see on a board with few notes, where the cells that make one often have none.
///
/// Impossible has no numbered levels: it is the techniques of last resort (forcing chains and nets,
/// Kraken and Mutant Fish, Death Blossom), which no other level expects. Like HoDoKu, which leaves
/// Kraken, Mutant and Franken Jellyfish and Death Blossom out of its default solver, no puzzle
/// below Impossible needs them. (Our Franken Fish stops at size 3, so it has no Franken Jellyfish.)
///
/// Raw values are stable identifiers (stored in puzzle banks, saved games and reports). Levels were
/// merged on 2027-01-01, and each kept the raw value of the old level it took the place of, so a raw
/// value's number isn't the level's: Medium 2 is "medium3". `init(stored:)` reads the retired ones.
public enum Level: String, CaseIterable, Comparable, Codable, Sendable {
    case beginner = "beginner2"
    case easy = "easy2"
    case medium1 = "medium2", medium2 = "medium3", medium3 = "medium4"
    case hard1 = "hard2", hard2 = "hard3", hard3 = "hard4"
    case expert1, expert2, expert3, expert4
    case master1, master2, master3
    case impossible

    /// Raw values of levels that no longer exist, and where their puzzles belong now. Easy 3 was the triples.
    private static let retired: [String: Level] = [
        "beginner1": .beginner, "beginner3": .easy, "easy1": .easy, "easy3": .medium3,
        "medium1": .medium1, "hard1": .hard1, "extreme": .impossible,
    ]

    /// Reads a raw value written by any build.
    public init?(stored raw: String) {
        guard let level = Level(rawValue: raw) ?? Self.retired[raw] else { return nil }
        self = level
    }

    /// Reads a level's name as typed in a command: "medium2" is Medium 2.
    public init?(named name: String) {
        let key = { (s: String) in s.lowercased().filter { $0 != " " } }
        guard let level = Self.allCases.first(where: { key($0.name) == key(name) }) else { return nil }
        self = level
    }

    public init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        guard let level = Level(stored: raw) else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Unknown level \(raw)"))
        }
        self = level
    }

    /// Position in `allCases`, easiest first.
    public var index: Int { Self.indices[self]! }
    private static let indices = Dictionary(uniqueKeysWithValues: allCases.enumerated().map { ($1, $0) })

    public static func < (a: Level, b: Level) -> Bool { a.index < b.index }

    /// The headline tier the level belongs to.
    public var tier: Difficulty {
        switch self {
        case .beginner: .beginner
        case .easy: .easy
        case .medium1, .medium2, .medium3: .medium
        case .hard1, .hard2, .hard3: .hard
        case .expert1, .expert2, .expert3, .expert4: .expert
        case .master1, .master2, .master3: .master
        case .impossible: .impossible
        }
    }

    /// The level's number within its tier (1 for the first), nil when it's the tier's only one.
    public var number: Int? {
        guard Self.levels(in: tier).count > 1 else { return nil }
        return index - Self.levels(in: tier)[0].index + 1
    }

    /// "Medium 3", or just the tier's name when it's the only level: "Easy".
    public var name: String { number.map { "\(tier.name) \($0)" } ?? tier.name }

    /// The techniques this level introduces, in teaching order.
    public var newTechniques: [Technique] {
        switch self {
        case .beginner: [.fullHouse, .hiddenSingleBox, .nakedSingle, .hiddenSingleLine]
        case .easy: [.pairSingleBox, .pairSingleLine, .pointing, .claiming, .lockedPair, .nakedPair, .hiddenPair]
        case .medium1: [.xWing, .finnedXWing, .sashimiXWing, .skyscraper, .twoStringKite, .turbotFish]
        case .medium2: [.uniqueRectangle1, .uniqueRectangle2, .uniqueRectangle5, .bugPlusOne]
        case .medium3: [.uniqueRectangle4, .lockedTriple, .nakedTriple, .hiddenTriple, .nakedQuad, .hiddenQuad]
        case .hard1: [.xyWing, .xyzWing, .remotePair, .wWing, .emptyRectangle]
        case .hard2: [.swordfish, .jellyfish]
        case .hard3: [.uniqueRectangle3, .uniqueRectangle6, .uniqueRectangleMissing]
        case .expert1: [.hiddenRectangle, .avoidableRectangle, .avoidableRectangle2]
        case .expert2: [.simpleColoring, .colorWrap, .multiColoring]
        case .expert3: [.xChain, .xyChain, .wxyzWing]
        case .expert4: [.finnedSwordfish, .sashimiSwordfish, .finnedJellyfish, .sashimiJellyfish, .niceLoop]
        case .master1: [.discontinuousNiceLoop, .aic, .groupedAIC]
        case .master2: [.alsXZ, .alsXYWing, .sueDeCoq]
        case .master3: [.alsChain, .frankenFish]
        case .impossible: [.deathBlossom, .mutantFish, .krakenFish, .cellForcingChain, .unitForcingChain,
                        .forcingContradiction, .forcingNet, .bruteForce]
        }
    }

    /// Every technique a player at this level knows: this level's and all easier levels'.
    public var techniques: Set<Technique> { Self.cumulative[index] }
    private static let cumulative: [Set<Technique>] = {
        var all = Set<Technique>()
        return allCases.map { all.formUnion($0.newTechniques); return all }
    }()

    /// The levels of a tier, easiest first. Beginner, Easy and Impossible have just one.
    public static func levels(in tier: Difficulty) -> [Level] { byTier[tier] ?? [] }
    private static let byTier = Dictionary(grouping: allCases, by: \.tier)

    /// The tier's first and last levels.
    public static func first(in tier: Difficulty) -> Level { levels(in: tier).first! }
    public static func highest(in tier: Difficulty) -> Level { levels(in: tier).last! }

    /// The next level up, nil for Impossible.
    public var next: Level? { index + 1 < Self.allCases.count ? Self.allCases[index + 1] : nil }
}

extension Technique: Comparable {
    /// The level that introduces the technique.
    public var level: Level { Self.levels[self]! }
    private static let levels: [Technique: Level] = {
        var map: [Technique: Level] = [:]
        for l in Level.allCases { for t in l.newTechniques { map[t] = l } }
        return map
    }()

    /// Teaching order: by level, then the order the level lists its techniques in. "Easiest first"
    /// everywhere in the app and tools; the solver has its own order (`HumanSolver.allStrategies`).
    public var rank: Int { Self.ranks[self]! }
    private static let ranks: [Technique: Int] = Dictionary(uniqueKeysWithValues:
        Level.allCases.flatMap(\.newTechniques).enumerated().map { ($1, $0) })

    public static func < (a: Technique, b: Technique) -> Bool { a.rank < b.rank }
}
