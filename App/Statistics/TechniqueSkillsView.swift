import SwiftUI
import SudokuCore

/// Every technique the player has needed, grouped by difficulty, with their record on it.
struct TechniqueSkillsView: View {
    let skills: [Technique: TechniqueSkill]

    var body: some View {
        let tiers = Dictionary(grouping: skills.keys, by: \.difficulty)
        GlassPage(spacing: 24) {
            ForEach(Difficulty.allCases.filter { tiers[$0] != nil }, id: \.self) { d in
                GlassSection(title: d.name) {
                    ForEach(tiers[d]!.sorted(), id: \.self) { t in
                        TechniqueSkillRow(technique: t, skill: skills[t]!)
                            .buttonStyle(GlassRowStyle(chevron: true))
                    }
                }
            }
        }
        .navigationTitle("Techniques")
    }
}
