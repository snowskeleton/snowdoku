import SwiftUI
import SudokuCore

/// The Statistics sections on technique skill: what to practice and what the player has down.
/// Each move counts toward the hardest technique it needed (`TechniqueMove`), and a technique is
/// judged on its recent moves made with no hint and no mistake.
struct TechniqueSkillSections: View {
    let skills: [Technique: TechniqueSkill]

    /// Below this unaided share a technique is worth practicing; at or above `strongFrom` it's a strength.
    static let weakBelow = 0.75
    static let strongFrom = 0.85

    private var rated: [(Technique, TechniqueSkill)] { skills.filter { $0.value.isRated }.map { ($0.key, $0.value) } }

    var body: some View {
        let weak = rated.filter { $0.1.recentRate < Self.weakBelow }
            .sorted { $0.1.recentRate != $1.1.recentRate ? $0.1.recentRate < $1.1.recentRate : $0.0 < $1.0 }
            .prefix(3)
        // The hardest techniques the player has down are the interesting strengths, not the singles.
        let strong = rated.filter { $0.1.recentRate >= Self.strongFrom }.sorted { $0.0 > $1.0 }.prefix(3)
        if !weak.isEmpty {
            GlassSection(title: "Worth practicing") {
                ForEach(weak, id: \.0) { TechniqueSkillRow(technique: $0.0, skill: $0.1) }
            }
            .buttonStyle(GlassRowStyle(chevron: true))
        }
        if !strong.isEmpty {
            GlassSection(title: "Strongest techniques") {
                ForEach(strong, id: \.0) { TechniqueSkillRow(technique: $0.0, skill: $0.1) }
            }
            .buttonStyle(GlassRowStyle(chevron: true))
        }
        if !skills.isEmpty {
            GlassSection(footer: "Clean uses, last \(TechniqueSkill.recentLimit)") {
                NavigationLink("All techniques") { TechniqueSkillsView(skills: skills) }
                    .buttonStyle(GlassRowStyle(chevron: true))
            }
        }
    }
}
