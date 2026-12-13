import Foundation
import Testing
import SudokuCore
@testable import Snowdoku

/// Campaign steps: saved by key, older saves' steps retired (boss and endless carry over), and a
/// tutorial's help fading over its puzzles.
@Suite struct CampaignStepTests {
    func decode(_ json: String) throws -> CampaignStep {
        try JSONDecoder().decode(CampaignStep.self, from: Data(json.utf8))
    }

    @Test func roundTrips() throws {
        for step in [CampaignStep.tutorial(0), .tutorial(2), .race, .boss, .endless] {
            let data = try JSONEncoder().encode(step)
            #expect(try JSONDecoder().decode(CampaignStep.self, from: data) == step)
        }
    }

    @Test func olderStepsRetire() throws {
        #expect(try decode(#"{"spotlight":{"_0":1}}"#) == .retired)
        #expect(try decode(#"{"drills":{}}"#) == .retired)
        #expect(try decode(#"{"lesson":{"_0":0}}"#) == .retired)
        #expect(try decode(#"{"boss":{}}"#) == .boss)
        #expect(try decode(#"{"endless":{}}"#) == .endless)
        #expect(try decode(#""spotlight0""#) == .retired)
    }

    @Test func helpFades() {
        let stages = (0..<CampaignChapter.tutorialSolves).map(TutorialStage.init(solves:))
        #expect(stages == [.guided, .digit, .digit, .alone])
        #expect(TutorialStage(solves: 9) == .alone)
    }

    @Test func everyChapterHasATutorialPerTechnique() {
        for ch in CampaignChapter.all {
            #expect(ch.steps.filter { if case .tutorial = $0 { true } else { false } }.count == ch.family.count)
            #expect(ch.steps.suffix(2) == [.boss, .endless])
        }
    }
}
