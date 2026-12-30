import Foundation

/// One line of a game's journal, at game time `t` (seconds, pauses excluded).
public struct Entry: Equatable, Sendable {
    public enum Kind: Equatable, Sendable {
        /// A change to the board: one undo step.
        case action(Action)
        case undo
        case redo
        /// Back to the first `n` steps of the timeline, dropping the rest (no redo): the
        /// wrong-digits hint going back to the last board with no wrong digit.
        case rewind(Int)
        /// A new hint was shown (rereading one isn't another).
        case hint
        /// A wrong digit was counted.
        case mistake(Candidate)
    }

    public var t: Double
    public var kind: Kind

    public init(t: Double, _ kind: Kind) { self.t = t; self.kind = kind }
}

/// A game as it was played: the starting position and every entry since, in order, never
/// rewritten. Undo and redo are entries too, so nothing is lost: counts of mistakes and hints
/// come from the whole journal, while the board comes from the *timeline*, the actions undo
/// hasn't taken back. Everything else a rule needs to know about the past (which notes a cell
/// has had, which notes Fill owns, what the last move did) is worked out from it here.
public struct Journal: Sendable, Equatable {
    /// The position the game started from: givens, or a drill or campaign game's mid-solve
    /// digits and notes.
    public private(set) var start: [CellState]
    public private(set) var entries: [Entry] = []

    /// Indexes into `entries` of the actions that make up the board's history. Those from
    /// `cursor` on were undone and can be redone, until a new action replaces them.
    public private(set) var timeline: [Int] = []
    public private(set) var cursor = 0

    // The board after `timeline[..<cursor]`.
    public private(set) var values: [UInt8]
    public private(set) var notes: [DigitMask]
    public private(set) var styles: [NoteKind]
    /// Every note each cell has had since it last held a digit. Hints use it to tell notes the
    /// player removed from ones they haven't written yet.
    public private(set) var everNoted: [DigitMask]
    /// The notes each cell lost to an elimination: removed by the player (not a stray note taken
    /// back at once), cleared by a placed digit, or eliminated by a hint. Adding a note back, Erase
    /// and Clear All Notes undo it; Unfill isn't an elimination. Kept while the cell holds a digit
    /// (which the rule ignores), so a digit taken back out finds them again. Smart Entry's
    /// evidence (`SmartEntry.isProven`).
    public private(set) var ruledOut: [DigitMask]
    /// Digits the player put in each cell and then took back out, until the player notes them
    /// there again or the cell next holds a digit: Smart Entry won't enter them on the next press.
    /// Taken back by an undo (`undonePlacements`; re-pressing the digit just placed is one), or
    /// later by pressing it on its cell (`Change.Cause.declined`).
    public private(set) var declined: [DigitMask]
    /// Notes Fill added that nothing has touched since: what Unfill takes back out.
    public private(set) var fillOwned: [DigitMask]
    /// Notes the last Unfill took out that nothing has touched since: what Fill puts back.
    public private(set) var refillable: [DigitMask]

    /// Wrong digits counted, and new hints shown, over the whole game (undo never lowers them).
    public private(set) var mistakes = 0
    public private(set) var hintsUsed = 0
    /// The last entry that changed the board: an action, undo, redo or rewind.
    private var lastBoardEntry: Int?
    /// Every player placement an undo took back, read off the undo entries (`noteUndo`): where in
    /// the timeline the undo left the cursor, the action just before it (nil at the start), and
    /// the digit. The fold declines the digit at that point while that action is still there.
    private var undonePlacements: [UndonePlacement] = []
    private struct UndonePlacement: Equatable, Sendable { var position: Int; var after: Int?; var digit: Candidate }

    public init(start: [CellState]) {
        precondition(start.count == 81)
        self.start = start
        values = start.map(\.value)
        notes = start.map(\.notes)
        styles = start.map(\.style)
        everNoted = notes
        ruledOut = Array(repeating: 0, count: 81)
        declined = Array(repeating: 0, count: 81)
        fillOwned = Array(repeating: 0, count: 81)
        refillable = Array(repeating: 0, count: 81)
    }

    /// A start with these digits and notes, drawn in the grid.
    public init(values: [UInt8], notes: [DigitMask]? = nil) {
        let n = notes ?? Array(repeating: 0, count: 81)
        self.init(start: (0..<81).map { CellState(value: values[$0], notes: n[$0]) })
    }

    // MARK: Reading the board

    public func cell(_ c: Int) -> CellState { CellState(value: values[c], notes: notes[c], style: styles[c]) }
    public var board: [CellState] { (0..<81).map(cell) }

    public var canUndo: Bool { cursor > 0 }
    public var canRedo: Bool { cursor < timeline.count }
    public var canUnfill: Bool { fillOwned.contains { $0 != 0 } }
    public var canRefill: Bool { refillable.contains { $0 != 0 } }
    /// How many entries have changed the board, so a view can save on it.
    public var count: Int { entries.count }

    /// The last thing that changed the board, if it was an action (not an undo, redo or rewind).
    public var latestAction: Action? {
        guard let i = lastBoardEntry, case .action(let a) = entries[i].kind else { return nil }
        return a
    }

    /// The notes the latest action added, if it was the player noting: a tap or a drag. Tapping
    /// one of them again takes it back out rather than letting Smart Entry fill it.
    public var justNoted: Set<Candidate> {
        guard let a = latestAction, a.source == .player else { return [] }
        switch a.command {
        case .toggleNote, .setNote:
            return Set(a.changes.flatMap { ch in Mask.digits(ch.addedNotes).map { Candidate(ch.cell, $0) } })
        default:
            return []
        }
    }

    /// The digit the latest action placed, if it was the player placing it: entering it again
    /// takes the placement back (Settings → re-entering undoes).
    public var latestPlacement: Candidate? { latestAction?.placement }

    /// Whether the wrong digit on the board in `m.cell` has been counted as a mistake since it went in
    /// (undone and redone, it's the same digit).
    public func isCounted(_ m: Candidate) -> Bool {
        let placed = timeline.prefix(cursor).last { i in
            guard case .action(let a) = entries[i].kind else { return false }
            return a.changes.contains { $0.cell == m.cell && $0.before.value != $0.after.value }
        } ?? 0
        return entries[placed...].contains { $0.kind == .mistake(m) }
    }

    /// How many undos reach the last board that `ok` accepts, or nil when no earlier board does.
    /// Only boards before the current one count.
    public func undos(toLast ok: ([UInt8]) -> Bool) -> Int? {
        var v = start.map(\.value)
        var best: Int?
        for k in 0..<cursor {
            if ok(v) { best = k }
            guard case .action(let a) = entries[timeline[k]].kind else { continue }
            for ch in a.changes { v[ch.cell] = ch.after.value }
        }
        return best.map { cursor - $0 }
    }

    // MARK: Writing

    /// Adds an action to the timeline (dropping anything undone) and applies it.
    @discardableResult
    public mutating func append(_ action: Action, at t: Double) -> Action {
        timeline.removeSubrange(cursor...)
        var a = action
        apply(&a)
        entries.append(Entry(t: t, .action(a)))
        timeline.append(entries.count - 1)
        cursor += 1
        lastBoardEntry = entries.count - 1
        return a
    }

    /// Adds changes to the latest action, while it's still the last thing that changed the
    /// board: a drag crossing another cell, auto-complete filling the next one.
    /// Returns false (and changes nothing) otherwise.
    @discardableResult
    public mutating func amend(with changes: [Change], command: Command? = nil) -> Bool {
        guard let i = lastBoardEntry, cursor == timeline.count, timeline.last == i,
              case .action(var a) = entries[i].kind else { return false }
        var extra = changes
        for k in extra.indices { applyChange(&extra[k], a.command) }
        a.changes += extra
        if let command { a.command = command }
        entries[i].kind = .action(a)
        return true
    }

    public mutating func undo(at t: Double) {
        guard canUndo else { return }
        entries.append(Entry(t: t, .undo))
        noteUndo()
        cursor -= 1
        lastBoardEntry = entries.count - 1
        refold()
    }

    public mutating func redo(at t: Double) {
        guard canRedo else { return }
        entries.append(Entry(t: t, .redo))
        cursor += 1
        lastBoardEntry = entries.count - 1
        refold()
    }

    /// Takes back the last `n` steps at once, for good: they can't be redone.
    public mutating func rewind(_ n: Int, at t: Double) {
        guard n > 0, n <= cursor else { return }
        entries.append(Entry(t: t, .rewind(cursor - n)))
        timeline.removeSubrange((cursor - n)...)
        cursor -= n
        if cursor == 0 { undonePlacements = [] }   // a fresh start: nothing is declined
        lastBoardEntry = entries.count - 1
        refold()
    }

    public mutating func noteHint(at t: Double) {
        entries.append(Entry(t: t, .hint))
        hintsUsed += 1
    }

    public mutating func noteMistake(_ m: Candidate, at t: Double) {
        entries.append(Entry(t: t, .mistake(m)))
        mistakes += 1
    }

    // MARK: Folding

    /// Before an undo moves the cursor back: remembers the placement it takes back, if any.
    private mutating func noteUndo() {
        // Not `Action.placement`: on loading, changes don't know their `before` yet. A player's
        // own change that leaves a digit is a placement (the rules never re-place the same digit).
        guard case .action(let a) = entries[timeline[cursor - 1]].kind, a.source == .player,
              let ch = a.changes.first(where: { ($0.cause == .direct || $0.cause == .smartEntry) && $0.after.value != 0 })
        else { return }
        let p = Candidate(ch.cell, Int(ch.after.value))
        undonePlacements.append(UndonePlacement(position: cursor - 1, after: cursor > 1 ? timeline[cursor - 2] : nil, digit: p))
    }

    /// Declines the placements undone at timeline position `k`, if the history before them is
    /// still the timeline's.
    private mutating func declineUndone(at k: Int) {
        let before = k > 0 ? timeline[k - 1] : nil
        for u in undonePlacements where u.position == k && u.after == before && values[u.digit.cell] == 0 {
            declined[u.digit.cell] |= Mask.bit(u.digit.digit)
        }
    }

    /// Applies an action's changes in order, filling in what each cell was before.
    private mutating func apply(_ a: inout Action) {
        switch a.command {
        case .unfill:
            refillable = fillOwned
            fillOwned = Array(repeating: 0, count: 81)
        case .clearAllNotes:
            fillOwned = Array(repeating: 0, count: 81)
            refillable = Array(repeating: 0, count: 81)
            ruledOut = Array(repeating: 0, count: 81)
        case .fill, .fillAll, .refill:
            refillable = Array(repeating: 0, count: 81)
        default:
            break
        }
        for k in a.changes.indices { applyChange(&a.changes[k], a.command) }
    }

    private mutating func applyChange(_ ch: inout Change, _ command: Command) {
        let c = ch.cell
        ch.before = cell(c)
        values[c] = ch.after.value
        notes[c] = ch.after.notes
        styles[c] = ch.after.style
        if ch.after.value != 0 { everNoted[c] = 0 } else { everNoted[c] |= ch.after.notes }
        if ch.after.value != 0 {
            // A digit keeps the cell's eliminations, so taking it back out (a decline) finds them.
            declined[c] = 0
        } else {
            switch command {
            case .clear, .clearAllNotes:
                ruledOut[c] = 0   // Erase or Clear All Notes: the player starts over
            default:
                ruledOut[c] &= ~ch.addedNotes
                declined[c] &= ~ch.addedNotes
                if ch.cause == .direct || ch.cause == .autoRemoved { ruledOut[c] |= ch.before.notes & ~ch.after.notes }
                if ch.cause == .declined && ch.before.value != 0 { declined[c] |= Mask.bit(Int(ch.before.value)) }
            }
        }
        switch command {
        case .fill, .fillAll, .refill:
            fillOwned[c] = (fillOwned[c] | ch.addedNotes) & ch.after.notes
        case .unfill, .clearAllNotes:
            break
        default:
            // A note anyone else adds or removes is theirs now; a digit ends Fill's claim.
            fillOwned[c] &= ~ch.changedNotes
            refillable[c] &= ~ch.changedNotes
            if ch.after.value != 0 { fillOwned[c] = 0; refillable[c] = 0 }
        }
    }

    /// Rebuilds the board from the start through the timeline up to the cursor. Cheap: a few
    /// thousand cell writes for a long game.
    private mutating func refold() {
        values = start.map(\.value)
        notes = start.map(\.notes)
        styles = start.map(\.style)
        everNoted = notes
        ruledOut = Array(repeating: 0, count: 81)
        declined = Array(repeating: 0, count: 81)
        fillOwned = Array(repeating: 0, count: 81)
        refillable = Array(repeating: 0, count: 81)
        for k in 0..<cursor {
            declineUndone(at: k)
            let i = timeline[k]
            guard case .action(var a) = entries[i].kind else { continue }
            apply(&a)
            entries[i].kind = .action(a)
        }
        declineUndone(at: cursor)
    }

    /// Replays loaded entries into the timeline, counts and board.
    private mutating func rebuild() {
        timeline = []; cursor = 0; mistakes = 0; hintsUsed = 0; lastBoardEntry = nil; undonePlacements = []
        for (i, e) in entries.enumerated() {
            switch e.kind {
            case .action:
                timeline.removeSubrange(cursor...)
                timeline.append(i); cursor += 1; lastBoardEntry = i
            case .undo:
                if cursor > 0 { noteUndo(); cursor -= 1 }; lastBoardEntry = i
            case .redo:
                if cursor < timeline.count { cursor += 1 }; lastBoardEntry = i
            case .rewind(let n):
                let n = min(n, cursor)
                timeline.removeSubrange(n...); cursor = n; lastBoardEntry = i
                if n == 0 { undonePlacements = [] }
            case .hint: hintsUsed += 1
            case .mistake: mistakes += 1
            }
        }
        refold()
    }
}

// MARK: Saving

/// Saved compactly: the start as three strings, each entry as one line of text, and each
/// action's changes as 4 bytes a cell (base64). A note toggle takes about 40 bytes.
extension Journal: Codable {
    private enum Keys: String, CodingKey { case v, n, s, e }

    private static let styleCodes: [NoteKind] = [.grid, .center, .auto]
    private static func code(_ k: NoteKind) -> UInt8 { UInt8(styleCodes.firstIndex(of: k)!) }

    public init(from decoder: Decoder) throws {
        let k = try decoder.container(keyedBy: Keys.self)
        let v = try k.decode(String.self, forKey: .v)
        let n = try k.decode(Data.self, forKey: .n)
        let s = try k.decode(String.self, forKey: .s)
        guard v.utf8.count == 81, n.count == 162, s.utf8.count == 81 else {
            throw DecodingError.dataCorruptedError(forKey: .v, in: k, debugDescription: "not a board")
        }
        let values = v.utf8.map { $0 &- 48 }
        let styles = s.utf8.map { Self.styleCodes[Int(min(2, $0 &- 48))] }
        self.init(start: (0..<81).map { CellState(value: values[$0], notes: DigitMask(n[2 * $0]) | DigitMask(n[2 * $0 + 1]) << 8, style: styles[$0]) })
        let lines = try k.decode([String].self, forKey: .e)
        entries = try lines.map { line in
            guard let e = Self.entry(line) else {
                throw DecodingError.dataCorruptedError(forKey: .e, in: k, debugDescription: "bad entry \(line)")
            }
            return e
        }
        rebuild()
    }

    public func encode(to encoder: Encoder) throws {
        var k = encoder.container(keyedBy: Keys.self)
        try k.encode(String(decoding: start.map { $0.value + 48 }, as: UTF8.self), forKey: .v)
        try k.encode(Data(start.flatMap { [UInt8($0.notes & 0xFF), UInt8($0.notes >> 8)] }), forKey: .n)
        try k.encode(String(decoding: start.map { Self.code($0.style) + 48 }, as: UTF8.self), forKey: .s)
        try k.encode(entries.map(Self.line), forKey: .e)
    }

    private static func time(_ t: Double) -> String {
        let r = (t * 10).rounded() / 10
        return r == r.rounded() ? String(Int(r)) : String(r)
    }

    static func line(_ e: Entry) -> String {
        let t = time(e.t)
        switch e.kind {
        case .action(let a):
            var bytes: [UInt8] = []
            for ch in a.changes {
                let s = ch.after
                bytes += [UInt8(ch.cell), s.value, UInt8(s.notes & 0xFF),
                          UInt8(s.notes >> 8 & 1) | code(s.style) << 1 | ch.cause.rawValue << 3]
            }
            return "A|\(t)|\(a.source.rawValue)|\(a.command.text)|\(Data(bytes).base64EncodedString())"
        case .undo: return "U|\(t)"
        case .redo: return "R|\(t)"
        case .rewind(let n): return "W|\(t)|\(n)"
        case .hint: return "H|\(t)"
        case .mistake(let m): return "M|\(t)|\(m.cell)|\(m.digit)"
        }
    }

    static func entry(_ line: String) -> Entry? {
        let f = line.split(separator: "|", omittingEmptySubsequences: false).map(String.init)
        guard f.count >= 2, let t = Double(f[1]) else { return nil }
        switch f[0] {
        case "A":
            guard f.count == 5, let src = f[2].first.flatMap(Action.Source.init(rawValue:)),
                  let cmd = Command(text: f[3]), let data = Data(base64Encoded: f[4]), data.count % 4 == 0 else { return nil }
            let b = [UInt8](data)
            var changes: [Change] = []
            for i in stride(from: 0, to: b.count, by: 4) {
                guard b[i] < 81, b[i + 1] <= 9, let cause = Change.Cause(rawValue: b[i + 3] >> 3) else { return nil }
                let style = styleCodes[Int(min(2, b[i + 3] >> 1 & 3))]
                let after = CellState(value: b[i + 1], notes: DigitMask(b[i + 2]) | DigitMask(b[i + 3] & 1) << 8, style: style)
                changes.append(Change(cell: Int(b[i]), before: after, after: after, cause: cause))
            }
            return Entry(t: t, .action(Action(source: src, command: cmd, changes: changes)))
        case "U": return Entry(t: t, .undo)
        case "R": return Entry(t: t, .redo)
        case "W": guard f.count == 3, let n = Int(f[2]) else { return nil }; return Entry(t: t, .rewind(n))
        case "H": return Entry(t: t, .hint)
        case "M": guard f.count == 4, let c = Int(f[2]), let d = Int(f[3]) else { return nil }; return Entry(t: t, .mistake(Candidate(c, d)))
        default: return nil
        }
    }
}

// MARK: Transforming

extension Journal {
    /// The same game seen through `t` (rotated, mirrored, relabeled…): the start, every entry
    /// and every cell and digit they name, moved and relabeled. Nothing is added or dropped, so
    /// undo, redo, counts and everything folded from them come out the same.
    public func transformed(by t: GridTransform) -> Journal {
        func state(_ s: CellState) -> CellState { CellState(value: t.digit(s.value), notes: t.mask(s.notes), style: s.style) }
        var j = Journal(start: t.cells(start.map(state)))
        j.entries = entries.map { e in
            switch e.kind {
            case .action(let a):
                let changes = a.changes.map { Change(cell: t.cell($0.cell), before: state($0.before), after: state($0.after), cause: $0.cause) }
                return Entry(t: e.t, .action(Action(source: a.source, command: a.command.transformed(by: t), changes: changes)))
            case .mistake(let m):
                return Entry(t: e.t, .mistake(t.candidate(m)))
            default:
                return e
            }
        }
        j.rebuild()
        return j
    }
}

extension Command {
    /// The command with its cells and digits moved by `t`.
    public func transformed(by t: GridTransform) -> Command {
        switch self {
        case let .place(d, c): .place(digit: t.digit(d), cell: t.cell(c))
        case let .toggleNote(d, c, k, confirms): .toggleNote(digit: t.digit(d), cell: t.cell(c), kind: k, confirms: confirms)
        case let .setNote(d, cells, adding, k): .setNote(digit: t.digit(d), cells: cells.map(t.cell), adding: adding, kind: k)
        case let .clear(cells): .clear(cells: cells.map(t.cell))
        case let .restyle(cells, k): .restyle(cells: cells.map(t.cell), kind: k)
        default: self
        }
    }
}
