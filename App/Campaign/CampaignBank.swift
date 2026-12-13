import Foundation
import SudokuCore

/// The campaign's puzzles, bundled with the app (`Resources/Campaign.json`, picked by
/// `sudokugen campaign-merge`). Each pool keeps the file's order: a tutorial plays its pool in order
/// (simplest opening first), the rest are alternates for retries.
enum CampaignBank {
    struct PoolKey: Hashable {
        var chapter: String
        var kind: CampaignKind
        var member: Technique?
    }

    static let pools: [PoolKey: [CampaignPuzzle]] = {
        guard let url = Bundle.main.url(forResource: "Campaign", withExtension: "json") else {
            Metrics.report(BundledDataError("Campaign.json")); return [:]
        }
        let list: [CampaignPuzzle]
        do { list = try JSONDecoder().decode([CampaignPuzzle].self, from: Data(contentsOf: url)) } catch {
            Metrics.report(BundledDataError("Campaign.json", error)); return [:]
        }
        return Dictionary(grouping: list) { PoolKey(chapter: $0.chapter, kind: $0.kind, member: $0.member) }
    }()

    static var isEmpty: Bool { pools.isEmpty }

    static func pool(_ ch: CampaignChapter, _ step: CampaignStep) -> [CampaignPuzzle] {
        guard let kind = step.kind else { return [] }
        return pools[PoolKey(chapter: ch.id, kind: kind, member: ch.member(for: step))] ?? []
    }
}
