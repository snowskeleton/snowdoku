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
        /// How the keys enter digits, from the settings.
        var style: EntryStyle
        /// The mode switch.
        var padMode: PadMode
        var notation: NoteNotation
    }

    /// What a digit from `source` enters.
    /// - Smart Entry: always a note.
    /// - Notes pad, Shift, Shift-click: a note in the notation.
    /// - Main pad or a plain key: with the mode switch, what it says; with two pads, the digit.
    static func mode(for source: KeySource, in ctx: Context) -> EntryMode {
        if ctx.style == .smart { return notes(in: ctx) }
        switch source {
        case .notesPad, .keyboard(shift: true):
            return notes(in: ctx)
        case .mainPad, .keyboard(shift: false):
            return ctx.style == .modeSwitch ? onePad(ctx.padMode, ctx.notation) : .value
        }
    }

    /// A note no Notes or Center key picked a style for: the notes pad, Shift, a drag's switch to notes.
    static func notes(in ctx: Context) -> EntryMode { .note(noteKind(in: ctx)) }

    /// How such a note is drawn (Fill's and a hint's too): in the Manual / Auto notation. Smart Entry
    /// has no keys to redraw a cell with, so its notes are always Auto ones, which follow the
    /// setting when it changes (`Game.drawsCentered`), as does a digit already armed.
    static func noteKind(in ctx: Context) -> NoteKind { ctx.style == .smart ? .auto : ctx.notation.kind }

    /// What the one-pad switch's mode enters.
    static func onePad(_ m: PadMode, _ notation: NoteNotation) -> EntryMode {
        m == .digits ? .value : .note(m.noteKind(notation))
    }
}
