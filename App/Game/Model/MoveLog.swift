#if DEBUG && (os(macOS) || targetEnvironment(simulator))
import Foundation
import SudokuCore

/// Developer move log (DEBUG builds on the Mac and in the simulator): every player action on a game, written live as JSON
/// lines to `~/Library/Logs/Snowdoku/MoveLogs/`,
/// one file per game, with `latest.jsonl` linking to the game played last.
///
/// The first line (`"type": "start"`, or `"resume"` after a relaunch) holds the whole `GameRecord`
/// and the app's settings; each later line (`"type": "move"`) one action (`op`, `args`) and the
/// board it left (`state`), plus any settings changed since the line before (`prefs`).
/// `-replay <file> [-replaySteps n]` plays a log back (`GameStore.replay`).
@MainActor
enum MoveLog {
    /// How deep inside traced actions we are: only the outermost is logged.
    static var depth = 0
    /// Set while a replay applies logged moves, so they aren't logged again.
    static var suspended = false
    /// The games that log: those a `GameStore` puts on screen (not technique-page examples).
    private static var watched = Set<UUID>()
    private static var files: [UUID: Writer] = [:]
    private static var latest: UUID?

    static func watch(_ g: Game?) { if let g { watched.insert(g.id) } }

    /// `~/Library/Logs/Snowdoku/MoveLogs`, in the real home folder (outside the sandbox container,
    /// which macOS won't let other apps list), allowed by `Snowdoku-Debug.entitlements`.
    /// In the simulator, the app's own Application Support folder, which is a plain folder on the Mac.
    static var folder: URL {
        #if targetEnvironment(simulator)
        return URL.applicationSupportDirectory.appending(path: "MoveLogs", directoryHint: .isDirectory)
        #else
        let home = getpwuid(getuid()).flatMap { $0.pointee.pw_dir.map { String(cString: $0) } } ?? NSHomeDirectory()
        return URL(filePath: home).appending(path: "Library/Logs/Snowdoku/MoveLogs", directoryHint: .isDirectory)
        #endif
    }

    static func begin(_ g: Game, _ op: String, _ args: [String: Any]) -> MoveTrace {
        depth += 1
        guard depth == 1, !suspended, watched.contains(g.id) else { return MoveTrace(game: nil, op: op, args: [:]) }
        // The header records the board before the first action, so a replay starts there.
        if files[g.id] == nil { files[g.id] = Writer(g) }
        if latest != g.id { latest = g.id; files[g.id]?.linkLatest() }
        return MoveTrace(game: g, op: op, args: args)
    }

    static func end(_ t: MoveTrace) {
        depth -= 1
        guard let g = t.game, let w = files[g.id] else { return }
        w.move(g, t.op, t.args)
    }

    /// The settings that change how input behaves: every short app-owned value in UserDefaults.
    static func prefs() -> [String: Any] {
        let skip = ["Apple", "NS", "com.apple", "AK", "WebKit", "MSV", "PK", "GK", "INNext"]
        return UserDefaults.standard.dictionaryRepresentation().filter { k, v in
            guard !skip.contains(where: k.hasPrefix) else { return false }
            switch v {
            case let s as String: return s.count < 200
            case is NSNumber: return true
            default: return false
            }
        }
    }

    /// One game's file.
    @MainActor private final class Writer {
        let url: URL
        let handle: FileHandle?
        var count = 0
        var lastPrefs: [String: Any]

        init(_ g: Game) {
            let fm = FileManager.default
            try? fm.createDirectory(at: MoveLog.folder, withIntermediateDirectories: true)
            let suffix = "-\(g.id.uuidString.prefix(8)).jsonl"
            let existing = (try? fm.contentsOfDirectory(atPath: MoveLog.folder.path(percentEncoded: false)))?.first { $0.hasSuffix(suffix) }
            let stamp = Date.now.formatted(.iso8601.year().month().day().dateSeparator(.dash).time(includingFractionalSeconds: false).timeSeparator(.omitted))
            let name = existing ?? "\(stamp)-\(g.title.filter { $0.isLetter || $0.isNumber })\(suffix)"
            url = MoveLog.folder.appending(path: name)
            if existing == nil { fm.createFile(atPath: url.path(percentEncoded: false), contents: nil) }
            handle = try? FileHandle(forWritingTo: url)
            _ = try? handle?.seekToEnd()
            lastPrefs = MoveLog.prefs()
            var game: Any = [:]
            if let data = try? JSONEncoder().encode(g.record), let obj = try? JSONSerialization.jsonObject(with: data) { game = obj }
            write(["type": existing == nil ? "start" : "resume", "time": Date.now.ISO8601Format(), "title": g.title,
                   "prefs": lastPrefs, "state": MoveLog.state(g), "game": game])
            print("MoveLog: \(url.path(percentEncoded: false))")
        }

        func move(_ g: Game, _ op: String, _ args: [String: Any]) {
            count += 1
            var line: [String: Any] = ["type": "move", "n": count, "t": (g.elapsed() * 10).rounded() / 10, "op": op, "args": args,
                                       "state": MoveLog.state(g)]
            let now = MoveLog.prefs()
            let changed = now.filter { k, v in (lastPrefs[k] as? NSObject) != (v as? NSObject) }
            let removed = lastPrefs.keys.filter { now[$0] == nil }
            if !changed.isEmpty || !removed.isEmpty {
                line["prefs"] = changed.merging(removed.map { ($0, NSNull()) }) { a, _ in a }
                lastPrefs = now
            }
            write(line)
        }

        func linkLatest() {
            let link = MoveLog.folder.appending(path: "latest.jsonl")
            try? FileManager.default.removeItem(at: link)
            try? FileManager.default.createSymbolicLink(at: link, withDestinationURL: url)
        }

        private func write(_ obj: [String: Any]) {
            guard var data = try? JSONSerialization.data(withJSONObject: obj, options: [.sortedKeys, .withoutEscapingSlashes]) else { return }
            data.append(0x0A)
            try? handle?.write(contentsOf: data)
        }
    }

    /// The board and input state after an action, compactly: `values` is 81 characters ('.' empty),
    /// notes map cell names to digits, with how each cell draws them.
    static func state(_ g: Game) -> [String: Any] {
        let name = Geometry.cellName
        var s: [String: Any] = [
            "values": String((0..<81).map { g.value($0) == 0 ? "." : Character(String(g.value($0))) }),
            "notes": Dictionary(uniqueKeysWithValues: (0..<81).filter { g.notes[$0] != 0 }.map { c in
                (name(c), (1...9).filter { g.notes[c] & Mask.bit($0) != 0 }.map(String.init).joined()) }),
            "padMode": "\(g.padMode)",
            "mistakes": g.mistakes, "hintsUsed": g.hintsUsed,
        ]
        let centered = (0..<81).filter { g.notes[$0] != 0 && g.noteKind($0) == .center }.map(name)
        let auto = (0..<81).filter { g.notes[$0] != 0 && g.noteKind($0) == .auto }.map(name)
        if !centered.isEmpty { s["centeredNotes"] = centered }
        if !auto.isEmpty { s["autoNotes"] = auto }
        let wrong = (0..<81).filter(g.isWrong).map(name)
        if !wrong.isEmpty { s["wrong"] = wrong }
        if let c = g.selected { s["selected"] = name(c) }
        if g.multiSelection.count > 1 { s["multiSelection"] = g.multiSelection.array.map(name) }
        if let a = g.armed { s["armed"] = ["digit": a.digit, "small": a.small, "kind": "\(a.kind)"] }
        if let d = g.lastDigit { s["lastDigit"] = d }
        if let h = g.hint { s["hint"] = ["level": "\(h.level)", "kind": describe(h.hint)] }
        if let c = g.coach { s["coach"] = c.text }
        if let u = g.unrevealed { s["unrevealed"] = "\(name(u.cell))=\(u.digit)" }
        if let r = g.revealed { s["revealed"] = "\(name(r.cell))=\(r.digit)" }
        if g.drill != nil { s["drillState"] = g.drillState.rawValue }
        if g.canAutoComplete { s["canAutoComplete"] = true }
        if g.isComplete { s["complete"] = true }
        return s
    }

    private static func describe(_ h: Hint) -> String {
        switch h {
        case .solved: "solved"
        case .wrongValues(let cs): "wrongValues \(cs.map(Geometry.cellName).joined(separator: ","))"
        case .missingCandidates(let cs): "missingCandidates \(cs.map { "\(Geometry.cellName($0.cell))=\($0.digit)" }.joined(separator: ","))"
        case .unfinishedNotes: "unfinishedNotes"
        case .clashingNotes(let c): "clashingNotes \(c.notes.map { "\(Geometry.cellName($0.cell))=\($0.digit)" }.joined(separator: ","))"
        case .move(let m): "move \(m.title): \(m.hintText(.answer))"
        case .step(let s, _): "step \(s.technique.name): \(s.explanation)"
        }
    }
}
#endif
