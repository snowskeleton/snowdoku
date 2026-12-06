/// One cell as the player sees it: its digit (0 = empty), its notes, and how they're drawn.
public struct CellState: Equatable, Sendable {
    public var value: UInt8
    public var notes: DigitMask
    public var style: NoteKind

    public init(value: UInt8 = 0, notes: DigitMask = 0, style: NoteKind = .grid) {
        self.value = value; self.notes = notes; self.style = style
    }
}

/// What one action did to one cell. An action has at most one change per cell.
public struct Change: Equatable, Sendable {
    /// Why the cell changed: what the player asked for, or a rule that followed from it.
    public enum Cause: UInt8, Sendable {
        /// The command itself: the digit placed, the note toggled, the cell cleared.
        case direct
        /// A note taken from a peer because the same digit was placed (Settings → auto-remove notes).
        case autoRemoved
        /// A note tap that Smart Entry turned into the digit.
        case smartEntry
        /// Notes Fill (or Fill All, or Fill after Unfill) put in or took out.
        case filled
        /// A note removed right after it was added (a stray touch taken back): it doesn't count
        /// as ruled out (`Journal.ruledOut`).
        case takenBack
        /// Smart Entry's digit taken back out by pressing it on its cell, some time after it went
        /// in: the cell is emptied (`Journal.declined`). Right after, the press is an undo. Older
        /// games also have it for those, with the cell's other notes and peers' copies put back.
        case declined
    }

    public var cell: Int
    /// The cell before the action. Not saved: the journal works it out again when it loads.
    public var before: CellState
    public var after: CellState
    public var cause: Cause

    public init(cell: Int, before: CellState, after: CellState, cause: Cause) {
        self.cell = cell; self.before = before; self.after = after; self.cause = cause
    }

    /// Note bits this change added.
    public var addedNotes: DigitMask { after.notes & ~before.notes }
    /// Note bits this change added or removed.
    public var changedNotes: DigitMask { after.notes ^ before.notes }
}

/// One undo step: what was asked for, by whom, and every cell it changed.
public struct Action: Equatable, Sendable {
    public enum Source: Character, Sendable {
        case player = "p"
        /// The hint panel's Apply button.
        case hint = "h"
        /// The Finish pill.
        case autoComplete = "a"
        /// DEBUG launch arguments and test hooks.
        case debug = "d"
    }

    public var source: Source
    public var command: Command
    public var changes: [Change]

    public init(source: Source, command: Command, changes: [Change]) {
        self.source = source; self.command = command; self.changes = changes
    }

    /// The digit this action placed, if it was the player placing one (typed, or a note tap
    /// Smart Entry turned into the digit).
    public var placement: Candidate? {
        guard source == .player else { return nil }
        return changes.first { ($0.cause == .direct || $0.cause == .smartEntry) && $0.after.value != 0 && $0.after.value != $0.before.value }
            .map { Candidate($0.cell, Int($0.after.value)) }
    }
}
