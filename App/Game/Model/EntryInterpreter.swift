import SudokuCore

/// Where a digit came from: which pad key, or the keyboard.
enum KeySource: Equatable {
    /// The big digits (the only digits in the one-pad layout).
    case mainPad
    /// The two-pad layout's small digits.
    case notesPad
    /// A number key, with Shift (or a shifted number-row symbol) or without.
    case keyboard(shift: Bool)
}

/// The one place that decides what a digit enters: a value or a note, and in which style.
/// Views and `Game` ask it rather than working it out themselves.
enum EntryInterpreter {
    /// The settings and pad state that decide it.
    struct Context: Equatable {
        /// How the keys enter digits, as the game uses it (`Game.entryStyle`: no Smart Entry in drills).
        var style: EntryStyle
        /// The mode switch.
        var padMode: PadMode
        var notation: NoteNotation
    }

    /// What a digit from `source` enters.
    /// - Smart Entry: always a note, in the Manual / Auto notation.
    /// - Notes pad, Shift, Shift-click: a note in the notation.
    /// - Main pad or a plain key: with the mode switch, what it says; with two pads, the digit.
    static func mode(for source: KeySource, in ctx: Context) -> EntryMode {
        if ctx.style == .smart { return notes(ctx.notation) }
        switch source {
        case .notesPad, .keyboard(shift: true):
            return notes(ctx.notation)
        case .mainPad, .keyboard(shift: false):
            return ctx.style == .modeSwitch ? onePad(ctx.padMode, ctx.notation) : .value
        }
    }

    /// A note in the Manual / Auto notation: the notes pad, Shift, Fill, a drag's switch to notes.
    static func notes(_ notation: NoteNotation) -> EntryMode { .note(notation.kind) }

    /// What the one-pad switch's mode enters.
    static func onePad(_ m: PadMode, _ notation: NoteNotation) -> EntryMode {
        m == .digits ? .value : .note(m.noteKind(notation))
    }
}
