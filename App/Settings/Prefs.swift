import Foundation
import Observation
import SudokuCore

/// User preferences read by the model (views use @AppStorage with the same keys).
enum Prefs {
    /// `bool(forKey:)` also reads "YES" / "NO" launch arguments, which arrive as strings.
    static func bool(_ key: String, _ def: Bool) -> Bool {
        UserDefaults.standard.object(forKey: key) == nil ? def : UserDefaults.standard.bool(forKey: key)
    }
    static var autoRemoveNotes: Bool { bool("autoRemoveNotes", true) }
    static var autoComplete: Bool { bool("autoComplete", true) }
    static var autoCompleteThreshold: Int { UserDefaults.standard.object(forKey: "autoCompleteThreshold") as? Int ?? 15 }
    /// Shift-click on a cell enters the armed digit as a note, even when the big digit is armed.
    static var shiftClickNotes: Bool { bool("shiftClickNotes", true) }
    /// Right-click on a cell removes the armed digit's note.
    static var rightClickRemovesNote: Bool { bool("rightClickRemovesNote", true) }
    /// The note kind for the notes pad, Shift and Fill.
    static var noteNotation: NoteNotation { NoteNotation(rawValue: UserDefaults.standard.string(forKey: "noteNotation") ?? "") ?? .manual }
    /// A value can't be typed over another value; the player clears the cell first.
    static var protectValues: Bool { bool("protectValues", true) }
    /// A wrong digit that breaks no rule isn't shown or counted until the player's next move.
    static var delayMistakes: Bool { bool("delayMistakes", true) }
    /// Entering the digit just placed again undoes the placement (notes come back) instead of erasing it.
    static var reenterUndoes: Bool { bool("reenterUndoes", true) }
    static var mistakeMode: MistakeMode { MistakeMode(rawValue: UserDefaults.standard.string(forKey: "mistakeMode") ?? "") ?? .conflicts }
}
