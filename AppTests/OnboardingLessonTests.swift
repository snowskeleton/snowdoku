import Foundation
import Testing
import SudokuCore
@testable import Snowdoku

/// The introduction's lessons, played on their real board with the pad's own taps: the puzzle has to
/// make every step's gesture do what the step says.
@MainActor @Suite(.serialized) struct OnboardingLessonTests {
    init() {
        // A player with every help off sees the same lesson: it's played with the default settings.
        UserDefaults.standard.setVolatileDomain(["smartEntry": false, "autoRemoveNotes": false, "mistakeMode": "off"],
                                                forName: UserDefaults.argumentDomain)
    }

    func tap(_ d: Int, _ l: OnboardingLesson) {
        l.game.tapDigit(d, from: .mainPad)
        l.check(); l.check()
        l.keepSelection()
    }

    /// Does the current step the way it says to.
    func play(_ l: OnboardingLesson) {
        switch l.step.goal {
        case let .place(d, c):
            if !l.step.selects { l.game.tapCell(c) }
            if l.step.id == "hold" { l.game.holdKey(d); l.check() } else { tap(d, l) }
        case let .note(digits, _):
            for d in digits.sorted() { tap(d, l) }
        case .solve:
            for c in 0..<81 where l.game.value(c) == 0 { l.game.holdDigit(l.game.solution[c], at: c) }
            l.check()
        }
    }

    @Test(arguments: [OnboardingLevel.new, .familiar])
    func everyStepWorksAsItSays(_ level: OnboardingLevel) {
        let l = OnboardingLesson(level)
        for i in l.steps.indices {
            #expect(l.index == i && !l.isDone)
            play(l)
            #expect(l.isDone, "\(l.step.id)")
            if l.step.id == "place" { #expect(l.game.notes[16] == Mask.bit(1), "the 2 left the notes") }
            l.next()
        }
        #expect(l.game.mistakes == 0)
    }

    @Test func thePuzzleHasOneAnswer() {
        guard case .unique(let s) = BruteForce.analyze(OnboardingBoard.puzzle) else { Issue.record("not unique"); return }
        #expect(s == OnboardingBoard.solution)
    }

    @Test func aWrongDigitIsTakenBackWithTheReason() {
        let l = OnboardingLesson(.new)
        tap(7, l)
        #expect(l.game.notes[58] == 0 && l.game.value(58) == 0)
        #expect(l.feedback == "This row already has a 7.")
        tap(4, l)
        #expect(l.isDone && l.feedback == nil)
    }

    @Test func onlyTheStepsCellTakesInput() {
        let l = OnboardingLesson(.new)
        l.game.tapCell(16)
        #expect(l.game.selected == 58)
        l.game.tapCell(58)
        l.keepSelection()
        #expect(l.game.selected == 58, "a tap on the selected cell doesn't put it away")
    }

    @Test func aTapInTheHoldStepOnlyNotes() {
        let l = OnboardingLesson(.familiar)
        while l.step.id != "hold" { play(l); l.next() }
        tap(4, l)
        #expect(!l.isDone && l.game.notes[78] == Mask.bit(4))
        l.game.holdKey(4); l.check()
        #expect(l.isDone)
    }

    @Test func holdingInTheNotesStepDoesntSpoilTheNextOnes() {
        let l = OnboardingLesson(.familiar)
        l.game.holdKey(1); l.check(); l.check(); l.keepSelection()
        #expect(l.game.value(16) == 0 && !l.isDone)
        for _ in l.steps { play(l); #expect(l.isDone, "\(l.step.id)"); l.next() }
    }

    // MARK: Around it

    static func defaults() -> UserDefaults {
        let name = "OnboardingLessonTests"
        let d = UserDefaults(suiteName: name)!
        d.removePersistentDomain(forName: name)
        return d
    }

    @Test func onlyNewInstallsSeeIt() {
        let fresh = Self.defaults()
        Prefs.migrate(fresh)
        #expect(!fresh.bool(forKey: Onboarding.doneKey))
        for (key, value) in [("smartEntryIntroSeen", true as Any), ("lastActivity", Data([1]) as Any)] {
            let old = Self.defaults()
            old.set(3, forKey: "settingsVersion")
            old.set(value, forKey: key)
            Prefs.migrate(old)
            #expect(old.bool(forKey: Onboarding.doneKey), "\(key)")
            // Asking for it again from Settings sticks.
            old.set(false, forKey: Onboarding.doneKey)
            Prefs.migrate(old)
            #expect(!old.bool(forKey: Onboarding.doneKey))
        }
    }

    @Test func startSuitsThePlayer() {
        let store = GameStore(stats: StatsStore(), campaign: CampaignProgress())
        if case .campaign = store.start(for: .new) {} else { Issue.record("new players start with a lesson") }
        if case .newGame(.easy1) = store.start(for: .familiar) {} else { Issue.record("an easy game") }
        #expect(store.start(for: .expert) == nil)
        #expect(store.start(for: nil) == nil, "players from before the question")
    }

    @Test func tipsShowOnceAndOnlyToNewerPlayers() {
        let d = Self.defaults()
        #expect(!Tip.note.take(in: d), "not to players who never answered")
        OnboardingLevel.expert.save(in: d)
        #expect(!Tip.note.take(in: d))
        OnboardingLevel.new.save(in: d)
        #expect(Tip.note.take(in: d))
        #expect(!Tip.note.take(in: d))
        #expect(Tip.mistake.isDue(in: d))
    }

    @Test func aTipFollowsTheMove() {
        UserDefaults.standard.setVolatileDomain(["smartEntry": true, "delayMistakes": false], forName: UserDefaults.argumentDomain)
        let grid = Grid(SmartEntryGameTests.puzzle)!
        guard case .unique(let solution) = BruteForce.analyze(grid) else { return }
        let g = Game(GeneratedPuzzle(puzzle: grid, solution: solution, rating: Rater.rate(grid, solution: solution)))
        #expect(Tip.due(for: g, mistakes: .conflicts) == nil)
        g.fillNotes()
        #expect(Tip.due(for: g, mistakes: .conflicts) == nil, "Fill's notes aren't the player's")
        g.fillNotes()
        g.toggleNote(1, at: 2)
        #expect(Tip.due(for: g, mistakes: .conflicts) == .note)
        g.holdDigit(5, at: 2)
        #expect(Tip.due(for: g, mistakes: .conflicts) == .mistake)
        #expect(Tip.due(for: g, mistakes: .off) != .mistake)
    }
}
