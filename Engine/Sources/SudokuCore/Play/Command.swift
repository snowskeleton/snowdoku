/// What an action asked the board to do. `BoardRules` works out the cells it changes. Kept in
/// the journal so a solve can be read back (and Fill's toggle can find its own actions).
public enum Command: Equatable, Sendable {
    /// Put digit `d` in a cell (or, if it's already there, take it out).
    case place(digit: Int, cell: Int)
    /// Add or remove one note in one cell. `confirms`: Smart Entry may turn the tap into the digit.
    case toggleNote(digit: Int, cell: Int, kind: NoteKind, confirms: Bool)
    /// Add (or remove) one note in several cells: a drag, or a pad digit on a multi-selection.
    case setNote(digit: Int, cells: [Int], adding: Bool, kind: NoteKind)
    /// Erase: each cell loses its digit, or if it has none, its notes.
    case clear(cells: [Int])
    /// Redraw cells' notes in another style.
    case restyle(cells: [Int], kind: NoteKind)
    /// The Fill key, resolved by `BoardRules` into one of the next three.
    case fill(kind: NoteKind)
    /// Every candidate the placed digits allow, in every empty cell.
    case fillAll(kind: NoteKind)
    /// Fill pressed again: its notes nobody touched since come back out.
    case unfill
    /// Fill after Unfill: what Unfill took, less what's been touched or ruled out since.
    case refill(kind: NoteKind)
    case clearAllNotes
    /// The hint panel's Apply.
    case hint
    case autoComplete
    case debug

    /// Fill, Fill All, Unfill and Fill after Unfill.
    public var isFill: Bool {
        switch self {
        case .fill, .fillAll, .unfill, .refill: true
        default: false
        }
    }

    // MARK: Text form (saved games and logs)

    public var text: String {
        func list(_ cells: [Int]) -> String { cells.map(String.init).joined(separator: ",") }
        switch self {
        case let .place(d, c): return "place \(d) \(c)"
        case let .toggleNote(d, c, k, confirms): return "toggle \(d) \(c) \(k.rawValue) \(confirms ? 1 : 0)"
        case let .setNote(d, cells, adding, k): return "note \(d) \(list(cells)) \(adding ? 1 : 0) \(k.rawValue)"
        case let .clear(cells): return "clear \(list(cells))"
        case let .restyle(cells, k): return "restyle \(list(cells)) \(k.rawValue)"
        case let .fill(k): return "fill \(k.rawValue)"
        case let .fillAll(k): return "fillAll \(k.rawValue)"
        case .unfill: return "unfill"
        case let .refill(k): return "refill \(k.rawValue)"
        case .clearAllNotes: return "clearAllNotes"
        case .hint: return "hint"
        case .autoComplete: return "autoComplete"
        case .debug: return "debug"
        }
    }

    public init?(text: String) {
        let f = text.split(separator: " ", omittingEmptySubsequences: false).map(String.init)
        func int(_ i: Int) -> Int? { i < f.count ? Int(f[i]) : nil }
        func kind(_ i: Int) -> NoteKind? { i < f.count ? NoteKind(rawValue: f[i]) : nil }
        func list(_ i: Int) -> [Int]? {
            guard i < f.count else { return nil }
            if f[i].isEmpty { return [] }
            let cells = f[i].split(separator: ",").compactMap { Int($0) }
            return cells.count == f[i].split(separator: ",").count ? cells : nil
        }
        switch f.first {
        case "place": guard let d = int(1), let c = int(2) else { return nil }; self = .place(digit: d, cell: c)
        case "toggle": guard let d = int(1), let c = int(2), let k = kind(3), let x = int(4) else { return nil }
            self = .toggleNote(digit: d, cell: c, kind: k, confirms: x == 1)
        case "note": guard let d = int(1), let cs = list(2), let a = int(3), let k = kind(4) else { return nil }
            self = .setNote(digit: d, cells: cs, adding: a == 1, kind: k)
        case "clear": guard let cs = list(1) else { return nil }; self = .clear(cells: cs)
        case "restyle": guard let cs = list(1), let k = kind(2) else { return nil }; self = .restyle(cells: cs, kind: k)
        case "fill": guard let k = kind(1) else { return nil }; self = .fill(kind: k)
        case "fillAll": guard let k = kind(1) else { return nil }; self = .fillAll(kind: k)
        case "unfill": self = .unfill
        case "refill": guard let k = kind(1) else { return nil }; self = .refill(kind: k)
        case "clearAllNotes": self = .clearAllNotes
        case "hint": self = .hint
        case "autoComplete": self = .autoComplete
        case "debug": self = .debug
        default: return nil
        }
    }
}
