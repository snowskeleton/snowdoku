import Testing
@testable import Snowdoku

/// Counts on screen: plain pluralisation, never Foundation's `^[…](inflect: true)` markup, which
/// reached the chapter-complete card raw ("You used Full House ^[21 time](inflect: true).").
@MainActor struct CountedTextTests {
    @Test func countsAgree() {
        #expect(counted(1, "time") == "1 time")
        #expect(counted(21, "time") == "21 times")
        #expect(counted(0, "hint") == "0 hints")
        #expect(counted(2, "digit looks", "digits look") == "2 digits look")
    }

    @Test func chapterCompleteNote() {
        let many = CompletionView.usedNote("Full House", uses: 21, opens: "Hidden Single in a Box")
        #expect(many == "You used Full House 21 times. Hidden Single in a Box is open.")
        let one = CompletionView.usedNote("Full House", uses: 1, opens: nil)
        #expect(one == "You used Full House 1 time.")
        #expect(CompletionView.usedNote("Full House", uses: 0, opens: "Claiming") == "Claiming is open.")
        #expect(CompletionView.usedNote("Full House", uses: 0, opens: nil) == nil)
        for text in [many, one] { #expect(text?.contains("^[") == false) }
    }
}
