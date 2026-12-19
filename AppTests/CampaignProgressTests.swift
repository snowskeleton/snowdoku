import Foundation
import Testing
import SudokuCore
@testable import Snowdoku

/// Campaign progress: a tutorial's help fades over its puzzles and it's done after
/// `CampaignChapter.tutorialSolves`; beating the boss finishes the chapter and moves Up next on.
@MainActor @Suite(.serialized) struct CampaignProgressTests {
    static let key = "campaign"

    /// Runs `body` on a fresh progress, putting the saved one back afterwards.
    func withFreshProgress(_ body: (CampaignProgress) -> Void) {
        let saved = UserDefaults.standard.data(forKey: Self.key)
        UserDefaults.standard.removeObject(forKey: Self.key)
        defer { UserDefaults.standard.set(saved, forKey: Self.key) }
        body(CampaignProgress())
    }

    @Test func aTutorialsHelpFadesAndItCountsItsPuzzles() {
        withFreshProgress { p in
            let ch = CampaignChapter.all.first { !$0.asksQuestions }!
            #expect(p.nextStage(ch, 0) == .guided && p.upNext(ch) == .tutorial(0))
            p.recordTutorial(ch, 0)
            #expect(p.tutorialSolves(ch, 0) == 1 && p.nextStage(ch, 0) == .digit)
            for _ in 1..<CampaignChapter.tutorialSolves { p.recordTutorial(ch, 0) }
            #expect(p.isDone(ch, .tutorial(0)))
            #expect(p.upNext(ch) != .tutorial(0))
        }
    }

    @Test func beatingTheBossFinishesTheChapterAndUpNextMovesOn() {
        withFreshProgress { p in
            let first = CampaignChapter.all[0]
            #expect(p.nextStep?.chapter.id == first.id)
            p.complete(first, .boss)
            #expect(p.isComplete(first) && p.completedChapters == 1)
            #expect(p.nextStep?.chapter.id == CampaignChapter.all[1].id)
        }
    }
}
