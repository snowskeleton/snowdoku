/// The one place board changes are worked out: a command, the journal it applies to and the
/// player's settings in, the cells it changes out (with why each one changed). Placing a digit
/// clears the cell's notes and its peers' copies, a note tap Smart Entry has earned becomes
/// the digit, Fill toggles, and so on, the same whoever asked: a tap, a drag, a hint, auto-complete.
public enum BoardRules {
    public struct Settings: Sendable {
        /// Placing a digit removes that digit's notes from the cell's peers.
        public var autoRemoveNotes: Bool
        /// A digit can't be typed over another; the cell has to be cleared first.
        public var protectValues: Bool
        /// Entering the digit just placed again takes the placement back (an undo).
        public var reenterUndoes: Bool
        /// A note tap the player's notes have earned enters the digit (`SmartEntry`).
        public var smartEntry: Bool

        public init(autoRemoveNotes: Bool = true, protectValues: Bool = true, reenterUndoes: Bool = true, smartEntry: Bool = true) {
            self.autoRemoveNotes = autoRemoveNotes; self.protectValues = protectValues
            self.reenterUndoes = reenterUndoes; self.smartEntry = smartEntry
        }
    }

    public enum Outcome: Equatable, Sendable {
        /// Append an action with this command (Fill resolved to what it does) and these changes.
        case apply(Command, [Change])
        /// Typo protection: a digit typed over another. Nothing changes.
        case refuse(cell: Int)
        /// Re-entering the digit just placed: undo it.
        case undo
        case nothing
    }

    public static func resolve(_ command: Command, in j: Journal, settings: Settings) -> Outcome {
        var e = BoardEdit(j, autoRemoveNotes: settings.autoRemoveNotes)
        switch command {
        case let .place(d, c):
            let v = j.values[c]
            if v == UInt8(d) {
                if settings.reenterUndoes, j.latestPlacement == Candidate(c, d), j.canUndo { return .undo }
                e.setValue(0, at: c)
            } else if v != 0 && settings.protectValues {
                return .refuse(cell: c)
            } else {
                e.place(d, at: c)
            }

        case let .toggleNote(d, c, kind, confirms):
            guard j.values[c] == 0 else { return .nothing }
            if confirms && settings.smartEntry && earns(d, at: c, in: j) {
                e.place(d, at: c, cause: .smartEntry)
            } else if j.notes[c] & Mask.bit(d) != 0 {
                e.removeNote(d, at: c)
            } else {
                e.addNote(d, at: c, style: kind)
            }

        case let .setNote(d, cells, adding, kind):
            for c in cells where j.values[c] == 0 && (j.notes[c] & Mask.bit(d) != 0) != adding {
                if adding { e.addNote(d, at: c, style: kind) } else { e.removeNote(d, at: c) }
            }

        case let .clear(cells):
            for c in cells {
                if j.values[c] != 0 { e.setValue(0, at: c) } else { e.setNotes(0, at: c) }
            }

        case let .restyle(cells, kind):
            for c in cells { e.setStyle(kind, at: c) }

        case let .fill(kind):
            if j.canUnfill { return resolve(.unfill, in: j, settings: settings) }
            if j.canRefill { return resolve(.refill(kind: kind), in: j, settings: settings) }
            return resolve(.fillAll(kind: kind), in: j, settings: settings)

        case .unfill:
            for c in 0..<81 where j.fillOwned[c] != 0 { e.setNotes(j.notes[c] & ~j.fillOwned[c], at: c, cause: .filled) }

        case let .refill(kind):
            for c in 0..<81 where j.values[c] == 0 && j.refillable[c] != 0 {
                let back = j.refillable[c] & candidates(at: c, j.values) & ~j.notes[c]
                guard back != 0 else { continue }
                if j.notes[c] == 0 { e.setStyle(kind, at: c, cause: .filled) }
                e.setNotes(j.notes[c] | back, at: c, cause: .filled)
            }

        case let .fillAll(kind):
            for c in 0..<81 where j.values[c] == 0 {
                if j.notes[c] == 0 { e.setStyle(kind, at: c, cause: .filled) }
                e.setNotes(candidates(at: c, j.values), at: c, cause: .filled)
            }

        case .clearAllNotes:
            guard j.notes.contains(where: { $0 != 0 }) else { return .nothing }
            for c in 0..<81 where j.notes[c] != 0 { e.setNotes(0, at: c) }

        case .hint, .autoComplete, .debug:
            // Built by the caller with a `BoardEdit`.
            return .nothing
        }
        let changes = e.changes
        // A Fill always counts as a move, as the key promises; anything else that changes nothing isn't one.
        if changes.isEmpty && !command.isFill { return .nothing }
        return .apply(command, changes)
    }

    /// Smart Entry: whether tapping note `d` in `c` should enter it. The placed digits alone
    /// force it, or the player's notes earned it and it isn't a note the last move just added.
    public static func earns(_ d: Int, at c: Int, in j: Journal) -> Bool {
        guard j.notes[c] & Mask.bit(d) != 0 else { return false }
        if SmartEntry.isForced(d, at: c, values: j.values) { return true }
        return !j.justNoted.contains(Candidate(c, d))
            && SmartEntry.isEarned(d, at: c, values: j.values, notes: j.notes, everNoted: j.everNoted)
    }

    /// The digits no placed peer rules out.
    public static func candidates(at c: Int, _ values: [UInt8]) -> DigitMask {
        var m = Mask.all
        for p in Geometry.peers[c] where values[p] != 0 { m &= ~Mask.bit(Int(values[p])) }
        return m
    }
}

/// Changes to a board in progress, one per cell, against a journal's current board. Rules and
/// callers that build their own actions (hints, auto-complete) both use it, so a placement
/// always takes its notes and its peers' copies with it.
public struct BoardEdit {
    private let j: Journal
    private let autoRemoveNotes: Bool
    private var cells: [Int: CellState] = [:]
    private var causes: [Int: Change.Cause] = [:]
    private var order: [Int] = []

    public init(_ j: Journal, autoRemoveNotes: Bool) {
        self.j = j
        self.autoRemoveNotes = autoRemoveNotes
    }

    public func cell(_ c: Int) -> CellState { cells[c] ?? j.cell(c) }
    /// The board's digits with this edit's changes.
    public var values: [UInt8] { (0..<81).map { cell($0).value } }

    private mutating func set(_ c: Int, _ s: CellState, _ cause: Change.Cause) {
        if cells[c] == nil { order.append(c); causes[c] = cause }
        cells[c] = s
    }

    /// Puts `d` in `c`, clears its notes and, with auto-remove, the same note from its peers.
    public mutating func place(_ d: Int, at c: Int, cause: Change.Cause = .direct) {
        var s = cell(c)
        s.value = UInt8(d); s.notes = 0
        set(c, s, cause)
        guard autoRemoveNotes else { return }
        let bit = Mask.bit(d)
        for p in Geometry.peers[c] where cell(p).notes & bit != 0 {
            var q = cell(p); q.notes &= ~bit
            set(p, q, .autoRemoved)
        }
    }

    public mutating func setValue(_ v: UInt8, at c: Int, cause: Change.Cause = .direct) {
        var s = cell(c); s.value = v; set(c, s, cause)
    }

    /// Adds a note, drawn in `style` (a cell takes the style of the note last added to it).
    public mutating func addNote(_ d: Int, at c: Int, style: NoteKind, cause: Change.Cause = .direct) {
        var s = cell(c); s.notes |= Mask.bit(d); s.style = style; set(c, s, cause)
    }

    public mutating func removeNote(_ d: Int, at c: Int, cause: Change.Cause = .direct) {
        var s = cell(c); s.notes &= ~Mask.bit(d); set(c, s, cause)
    }

    public mutating func setNotes(_ m: DigitMask, at c: Int, cause: Change.Cause = .direct) {
        var s = cell(c); s.notes = m; set(c, s, cause)
    }

    public mutating func setStyle(_ k: NoteKind, at c: Int, cause: Change.Cause = .direct) {
        var s = cell(c); s.style = k; set(c, s, cause)
    }

    /// One change per cell that ended up different, in the order cells were first touched.
    public var changes: [Change] {
        order.compactMap { c in
            let b = j.cell(c), a = cells[c]!
            return a == b ? nil : Change(cell: c, before: b, after: a, cause: causes[c]!)
        }
    }
}
