import Foundation
import SudokuCore

/// What the one-pad layout's digits enter.
enum PadMode: CaseIterable {
    /// Values.
    case digits
    /// Notes drawn in the cell's 3x3 grid.
    case notes
    /// Notes drawn centered in the cell.
    case centerNotes

    /// The modes the switch shows. With Auto notes there is one note mode, drawn as the centered
    /// key, whose notes follow Auto.
    static func shown(_ notation: NoteNotation) -> [PadMode] {
        notation == .auto ? [.digits, .centerNotes] : allCases
    }

    /// The key that shows this mode as selected: with Auto notes, both note modes are the one key.
    func shown(_ notation: NoteNotation) -> PadMode {
        notation == .auto && self == .notes ? .centerNotes : self
    }

    /// The kind of note this mode enters (digits mode enters values, not notes). With Auto
    /// notes, every note mode enters Auto notes.
    func noteKind(_ notation: NoteNotation) -> NoteKind {
        if self != .digits && notation == .auto { return .auto }
        return self == .centerNotes ? .center : .grid
    }

    func title(_ notation: NoteNotation) -> String {
        switch self {
        case .digits: "Digits"
        case .notes: "Notes"
        case .centerNotes: notation == .auto ? "Notes" : "Center"
        }
    }

    /// The next mode on the switch (the N key).
    func next(_ notation: NoteNotation) -> PadMode {
        let all = Self.shown(notation)
        return all[(all.firstIndex(of: shown(notation))! + 1) % all.count]
    }
}
