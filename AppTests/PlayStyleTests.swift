import Foundation
import Testing
@testable import Snowdoku

/// Settings → Play style: a preset sets its settings, and the current one is read back from them.
@MainActor struct PlayStyleTests {
    /// An empty suite. Other suites put settings in the argument domain, which every suite reads,
    /// so it's cleared first (all of them run on the main actor, so none runs meanwhile).
    func fresh() -> UserDefaults {
        UserDefaults.standard.setVolatileDomain([:], forName: UserDefaults.argumentDomain)
        let name = "PlayStyleTests." + UUID().uuidString
        let d = UserDefaults(suiteName: name)!
        d.removePersistentDomain(forName: name)
        return d
    }

    @Test func untouchedSettingsAreSmart() {
        #expect(PlayStyle.current(in: fresh()) == .smart)
    }

    @Test func eachPresetReadsBackAfterApplying() {
        let d = fresh()
        for style in PlayStyle.allCases {
            style.apply(to: d)
            #expect(PlayStyle.current(in: d) == style)
        }
    }

    @Test func smartLeavesItsSettingsAsDefaults() {
        let d = fresh()
        PlayStyle.pencilAndPaper.apply(to: d)
        PlayStyle.smart.apply(to: d)
        #expect(PlayStyle.table.allSatisfy { d.object(forKey: $0.key) == nil })
    }

    @Test func anyChangeAfterwardsIsCustom() {
        let d = fresh()
        PlayStyle.classic.apply(to: d)
        d.set(false, forKey: "highlightNotes")
        #expect(PlayStyle.current(in: d) == nil)
        d.set(true, forKey: "highlightNotes")
        #expect(PlayStyle.current(in: d) == .classic, "putting it back matches again")
        d.set(false, forKey: SmartEntryLogicOption.hiddenPairs.key)
        #expect(PlayStyle.current(in: d) == nil, "the ruling-out toggles count too")
    }

    @Test func settingsAPresetLeavesAloneStayPut() {
        let d = fresh()
        d.set(PadLayout.twoPads.rawValue, forKey: "padLayout")
        d.set(false, forKey: "showTimer")
        PlayStyle.pencilAndPaper.apply(to: d)
        #expect(d.string(forKey: "padLayout") == PadLayout.twoPads.rawValue && d.object(forKey: "showTimer") as? Bool == false)
    }

    @Test func launchArgumentStringsCompareAsBooleans() {
        let d = fresh()
        d.set("NO", forKey: "smartEntry")
        d.set(MistakeMode.conflicts.rawValue, forKey: "mistakeMode")
        d.set(NoteNotation.manual.rawValue, forKey: "noteNotation")
        d.set(false, forKey: "smartEntrySkipsClashes")
        #expect(PlayStyle.current(in: d) == .classic)
    }
}
