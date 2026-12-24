import Testing
import SudokuCore
@testable import Snowdoku

/// What a digit enters for every source, layout, pad mode, Smart pad and notation: the one
/// table every pad key and keyboard shortcut goes through.
struct EntryInterpreterTests {
    typealias Ctx = EntryInterpreter.Context

    func mode(_ s: KeySource, _ layout: PadLayout, _ pad: PadMode = .digits, smart: Bool = false, _ n: NoteNotation = .manual) -> EntryMode {
        EntryInterpreter.mode(for: s, in: Ctx(style: EntryStyle(smartEntry: smart, layout: layout), padMode: pad, notation: n))
    }

    @Test func twoPads() {
        #expect(mode(.mainPad, .twoPads) == .value)
        #expect(mode(.keyboard(shift: false), .twoPads) == .value)
        #expect(mode(.notesPad, .twoPads) == .note(.grid))
        #expect(mode(.notesPad, .twoPads, .digits, .auto) == .note(.auto))
        #expect(mode(.keyboard(shift: true), .twoPads, .digits, .auto) == .note(.auto))
    }

    @Test func onePadFollowsItsSwitch() {
        #expect(mode(.mainPad, .onePad, .digits) == .value)
        #expect(mode(.mainPad, .onePad, .notes) == .note(.grid))
        #expect(mode(.mainPad, .onePad, .centerNotes) == .note(.center))
        #expect(mode(.keyboard(shift: false), .onePad, .centerNotes) == .note(.center))
        #expect(mode(.mainPad, .onePad, .notes, .auto) == .note(.auto), "Auto notes have one note mode")
        #expect(mode(.mainPad, .onePad, .centerNotes, .auto) == .note(.auto))
        #expect(mode(.keyboard(shift: true), .onePad, .digits) == .note(.grid), "Shift is a note in the notation")
    }

    @Test func theSmartPadAlwaysNotes() {
        for layout in PadLayout.allCases {
            for s in [KeySource.mainPad, .notesPad, .keyboard(shift: false), .keyboard(shift: true)] {
                #expect(mode(s, layout, .digits, smart: true, .auto) == .note(.auto))
                #expect(mode(s, layout, .centerNotes, smart: true, .manual) == .note(.auto), "Auto notes follow the setting when it changes")
            }
        }
    }

    @Test func armedDigitsKeepTheOldFields() {
        #expect(ArmedDigit(digit: 4, small: true, kind: .center) == ArmedDigit(digit: 4, mode: .note(.center)))
        #expect(ArmedDigit(digit: 4, small: false, kind: .center) == ArmedDigit(digit: 4, mode: .value))
        #expect(ArmedDigit(digit: 4, mode: .note(.auto)).small && ArmedDigit(digit: 4, mode: .note(.auto)).kind == .auto)
    }
}
