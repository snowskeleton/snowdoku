import SudokuCore

/// One step of a campaign chapter, in play order.
enum CampaignStep: Hashable, Sendable {
    /// A family member's tutorial, by its index in the family: four puzzles with less help each
    /// time (`TutorialStage`).
    case tutorial(Int)
    /// Ten of the chapter's drills against the clock, for a best time. Optional.
    case race
    case boss
    case endless
    /// A step of an older campaign (spotlight, practice, mixed, drills, lessons). Only old saved
    /// games have it; they're dropped.
    case retired

    /// The kind of puzzle the step plays from the bundled pools (nil for the race; a singles
    /// chapter's tutorial asks questions about drills instead, see `CampaignChapter.asksQuestions`).
    var kind: CampaignKind? {
        switch self {
        case .tutorial: .spotlight
        case .boss: .boss
        case .endless: .endless
        case .race, .retired: nil
        }
    }

    /// Stable key for saved progress.
    var key: String {
        switch self {
        case .tutorial(let i): "tutorial\(i)"
        case .race: "race"
        case .boss: "boss"
        case .endless: "endless"
        case .retired: "retired"
        }
    }

    init?(key: String) {
        if key.hasPrefix("tutorial"), let i = Int(key.dropFirst("tutorial".count)) { self = .tutorial(i) }
        else if key == "race" { self = .race }
        else if key == "boss" { self = .boss }
        else if key == "endless" { self = .endless }
        else { return nil }
    }
}

extension CampaignStep: Codable {
    private struct AnyKey: CodingKey {
        var stringValue: String
        var intValue: Int? { nil }
        init?(stringValue: String) { self.stringValue = stringValue }
        init?(intValue: Int) { nil }
    }

    /// Saved as its key. Saves from before the tutorials stored `{"spotlight":{"_0":0}}` and the
    /// like: boss and endless carry over, the rest are retired.
    init(from decoder: Decoder) throws {
        if let key = try? decoder.singleValueContainer().decode(String.self) {
            self = CampaignStep(key: key) ?? .retired
            return
        }
        let old = try decoder.container(keyedBy: AnyKey.self)
        switch old.allKeys.first?.stringValue {
        case "boss": self = .boss
        case "endless": self = .endless
        default: self = .retired
        }
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode(key)
    }
}

/// How much help a tutorial puzzle gives, by how many of the tutorial's puzzles came before it.
enum TutorialStage: Int, Codable, Sendable {
    /// The pattern drawn on the board with the candidates it removes, its digit picked out on the
    /// pad, and an explanation card.
    case guided
    /// Its digit picked out on the pad, so the board highlights it.
    case digit
    /// No help.
    case alone

    init(solves: Int) {
        switch solves {
        case 0: self = .guided
        case 1, 2: self = .digit
        default: self = .alone
        }
    }
}

extension CampaignChapter {
    /// Every step, in play order: a tutorial per family member, the race (when there are drills
    /// to race through), the boss and endless.
    var steps: [CampaignStep] {
        var s = family.indices.map(CampaignStep.tutorial)
        if family.contains(where: DrillBank.hasDrills) { s.append(.race) }
        return s + [.boss, .endless]
    }

    /// The singles chapters' tutorials ask questions about drills (`Spotlight`), narrowed from one
    /// exact question to the whole board; every other tutorial plays its spotlight pool.
    var asksQuestions: Bool { Spotlight.supports(lead) && DrillBank.hasDrills(for: lead) }

    /// A singles tutorial's question at each stage.
    func questionLevel(_ stage: TutorialStage) -> SpotlightLevel {
        switch stage {
        case .guided: .exact
        case .digit: .digit
        case .alone: .open
        }
    }

    /// The race of a singles chapter narrows each drill to one area, so it has one answer.
    var raceSpotlight: SpotlightLevel? { asksQuestions ? .area : nil }

    /// The family member a tutorial is about.
    func member(for step: CampaignStep) -> Technique? {
        guard case .tutorial(let i) = step else { return nil }
        return family[min(i, family.count - 1)]
    }

    func title(for step: CampaignStep) -> String {
        switch step {
        case .tutorial: family.count == 1 ? "Tutorial" : "Tutorial: \(member(for: step)!.name)"
        case .race: "Race"
        case .boss: "Boss"
        case .endless: "Endless"
        case .retired: title
        }
    }

    func subtitle(for step: CampaignStep) -> String {
        switch step {
        case .tutorial: "\(Self.tutorialSolves) puzzles, less help each time"
        case .race: "Find \(CampaignProgress.raceLength) as fast as you can"
        case .boss: "Win with no hints to finish"
        case .endless: "As many as you like"
        case .retired: ""
        }
    }
}

/// What a campaign game is part of. Saved with the game.
struct CampaignContext: Codable, Hashable, Sendable {
    var chapter: String
    var step: CampaignStep
    /// The bundled puzzle's givens (before its random transform), so retries can avoid it.
    var puzzleID: String?
    /// A tutorial puzzle's help (missing from other steps).
    var stage: TutorialStage? = nil

    var chapterInfo: CampaignChapter? { CampaignChapter.named(chapter) }

    /// The techniques this game is allowed to need, and the ones it's about.
    var allowed: Set<Technique> {
        guard let ch = chapterInfo else { return Set(Technique.allCases) }
        guard let kind = step.kind else { return ch.cumulative }
        return ch.allowed(kind, member: ch.member(for: step))
    }

    var focus: Set<Technique> {
        guard let ch = chapterInfo else { return [] }
        guard let kind = step.kind else { return ch.familySet }
        return ch.focusTechniques(kind, member: ch.member(for: step))
    }
}
