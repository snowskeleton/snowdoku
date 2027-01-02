#if DEBUG && (os(macOS) || targetEnvironment(simulator))
import Foundation
import SudokuCore

extension GameStore {
    /// Plays back a move log (`MoveLog`): starts its game from the header's record, with the logged
    /// settings in force (in the argument domain, so the Mac's own settings are left alone), applies
    /// the first `steps` moves (all of them by default), and checks each resulting state against the
    /// log. Mismatches go to `MoveLogs/replay-report.txt` and the console. A relative path is read
    /// from the MoveLogs folder (the sandbox can't read most other places).
    func replay(_ path: String, steps: Int?) async {
        let url = path.hasPrefix("/") ? URL(filePath: path) : MoveLog.folder.appending(path: path)
        guard let text = try? String(contentsOf: url, encoding: .utf8) else { errorMessage = "Can't read \(url.path(percentEncoded: false))"; return }
        let lines = text.split(separator: "\n").compactMap { try? JSONSerialization.jsonObject(with: Data($0.utf8)) as? [String: Any] }
        guard let header = lines.first, var gameObj = header["game"] as? [String: Any] else { errorMessage = "Not a move log"; return }
        if gameObj["journal"] == nil, let start = Self.legacyJournal(gameObj) { gameObj["journal"] = start }
        guard let data = try? JSONSerialization.data(withJSONObject: gameObj),
              var record = try? JSONDecoder().decode(GameRecord.self, from: data) else { errorMessage = "Not a move log"; return }
        // A fresh id, so the replay logs to its own file.
        record.id = UUID()
        var prefs = header["prefs"] as? [String: Any] ?? [:]
        UserDefaults.standard.setVolatileDomain(prefs, forName: UserDefaults.argumentDomain)
        let g = Game(record: record)
        game = g
        isPlaying = true

        var report: [String] = ["Replay of \(url.lastPathComponent)"]
        var mismatches = 0
        MoveLog.suspended = true
        let moves = lines.filter { $0["type"] as? String == "move" }
        for line in moves.prefix(steps ?? .max) {
            let n = line["n"] as? Int ?? 0
            let op = line["op"] as? String ?? ""
            let args = line["args"] as? [String: Any] ?? [:]
            if let changed = line["prefs"] as? [String: Any] {
                for (k, v) in changed { prefs[k] = v is NSNull ? nil : v }
                UserDefaults.standard.setVolatileDomain(prefs, forName: UserDefaults.argumentDomain)
            }
            if !(await apply(op, args, to: g)) { report.append("#\(n) \(op): unknown op"); mismatches += 1 }
            let expected = line["state"] as? [String: Any] ?? [:]
            // Logged before searches ran in the background: the hint came with the press.
            if expected["hint"] != nil { await g.planned() }
            let actual = MoveLog.state(g)
            if !same(expected, actual) {
                mismatches += 1
                let keys = Set(expected.keys).union(actual.keys).filter { !same(expected[$0], actual[$0]) }.sorted()
                report.append("#\(n) \(op) \(args): differs in \(keys.joined(separator: ", "))")
                for k in keys { report.append("    \(k): logged \(expected[k].map { "\($0)" } ?? "nil"), replay \(actual[k].map { "\($0)" } ?? "nil")") }
            }
        }
        MoveLog.suspended = false
        report.append("Applied \(min(steps ?? .max, moves.count)) of \(moves.count) moves; \(mismatches) mismatches.")
        let out = report.joined(separator: "\n")
        print(out)
        try? out.write(to: MoveLog.folder.appending(path: "replay-report.txt"), atomically: true, encoding: .utf8)
    }

    /// A log written before games were journals has the board as plain fields: start a journal
    /// there (no undo history), with its mistakes and hints counted, so old logs still replay.
    private static func legacyJournal(_ game: [String: Any]) -> Any? {
        struct Legacy: Decodable {
            var values: [UInt8]
            var notes: [UInt16]
            var centeredNotes: CellSet?
            var autoNotes: CellSet?
            var mistakes: Int?
            var hintsUsed: Int?
        }
        guard let data = try? JSONSerialization.data(withJSONObject: game),
              let old = try? JSONDecoder().decode(Legacy.self, from: data), old.values.count == 81, old.notes.count == 81 else { return nil }
        let style: (Int) -> NoteKind = { c in
            old.centeredNotes?.contains(c) == true ? .center : old.autoNotes?.contains(c) == true ? .auto : .grid
        }
        var j = Journal(start: (0..<81).map { CellState(value: old.values[$0], notes: old.notes[$0], style: style($0)) })
        for _ in 0..<(old.mistakes ?? 0) { j.noteMistake(Candidate(0, 0), at: 0) }
        for _ in 0..<(old.hintsUsed ?? 0) { j.noteHint(at: 0) }
        guard let encoded = try? JSONEncoder().encode(j) else { return nil }
        return try? JSONSerialization.jsonObject(with: encoded)
    }

    private func same(_ a: Any?, _ b: Any?) -> Bool {
        func json(_ x: Any?) -> Data? {
            guard let x else { return nil }
            return try? JSONSerialization.data(withJSONObject: ["v": x], options: .sortedKeys)
        }
        return json(a) == json(b)
    }

    private func apply(_ op: String, _ a: [String: Any], to g: Game) async -> Bool {
        let cell = a["cell"] as? Int ?? 0, digit = a["digit"] as? Int ?? 0
        func flag(_ k: String) -> Bool { a[k] as? Bool ?? false }
        func noteKind(_ k: String = "kind") -> NoteKind {
            switch a[k] as? String { case "center": .center; case "auto": .auto; default: .grid }
        }
        func padMode(_ k: String = "mode") -> PadMode { PadMode.allCases.first { "\($0)" == a[k] as? String } ?? .digits }
        switch op {
        case "undo": g.undo()
        case "redo": g.redo()
        case "tapCell": g.tapCell(cell, asNote: flag("asNote"))
        case "tapDigit": g.tapDigit(digit, small: flag("small"), kind: noteKind())
        case "clearSelection": g.clearSelection()
        case "place": g.place(digit, at: cell)
        case "holdDigit": g.holdDigit(digit, at: cell)
        case "holdKey": g.holdKey(digit)
        case "removeArmedNote":   // the right-click setting, since removed: take out the armed digit's note
            if let a = g.armed, g.notes[cell] & Mask.bit(a.digit) != 0 { g.toggleNote(a.digit, at: cell, confirms: false) }
        case "beginStroke": g.beginStroke(at: cell, onePad: flag("onePad"))
        case "extendStroke": g.extendStroke(to: cell)
        case "endStroke": g.endStroke()
        case "switchEntryMode": g.switchEntryMode(onePad: flag("onePad"))
        case "choosePadMode": g.choosePadMode(padMode())
        case "toggleNote": g.toggleNote(digit, at: cell, kind: noteKind(), confirms: flag("confirms"))
        case "erase": g.erase()
        case "fillNotes": g.fillNotes()
        case "fillAllNotes": g.fillAllNotes()
        case "clearAllNotes": g.clearAllNotes()
        case "moveSelection":
            let kind: Game.MoveKind = switch a["kind"] as? String { case "box": .box; case "edge": .edge; default: .cell }
            g.moveSelection(dr: a["dr"] as? Int ?? 0, dc: a["dc"] as? Int ?? 0, kind: kind)
        case "autoComplete": await g.autoComplete(animated: false)
        case "requestHint": g.requestHint()
        case "planFound": await g.planned()
        case "applyHint": g.applyHint()
        case "setSelected": g.selected = cell < 0 ? nil : cell
        case "setArmed": g.armed = a["digit"] == nil ? nil : ArmedDigit(digit: digit, small: flag("small"), kind: noteKind())
        case "setPadMode": g.padMode = padMode()
        case "closeHint": g.hint = nil
        case "setHighlighting":
            let v = a["brush"] as? Int ?? 0
            g.highlighting = !flag("on") ? nil : HighlightColor(rawValue: UInt8(v)).map { .color($0) } ?? .eraser
        case "clearHighlights": g.clearHighlights()
        case "restart": g.restart()
        case "shuffle":
            guard let map = a["digitMap"] as? [Int], let rows = a["rowOrder"] as? [Int], let cols = a["colOrder"] as? [Int] else { return false }
            g.shuffle(GridTransform(digitMap: map.map(UInt8.init), rowOrder: rows, colOrder: cols, transpose: flag("transpose")))
        case "closeCoach": g.coach = nil
        case "setDrillState": g.drillState = DrillState(rawValue: a["state"] as? String ?? "") ?? g.drillState
        default: return false
        }
        return true
    }
}
#endif
