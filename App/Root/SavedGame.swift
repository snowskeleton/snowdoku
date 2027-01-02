import Foundation

/// An unfinished game in its slot, with when it was last played.
struct SavedGame: Codable {
    var record: GameRecord
    var savedAt: Date

    /// As `Game.title`.
    var title: String {
        if let ch = record.campaign?.chapterInfo, let step = record.campaign?.step { return "\(ch.title) · \(ch.title(for: step))" }
        if let drill = record.drill { return "Drill: \(drill.technique.name)" }
        if let practice = record.practice { return "Practice: \(practice.name)" }
        if record.imported == true { return "Imported · \(record.level?.name ?? record.difficulty.name)" }
        return record.dailyKey != nil ? "Daily" : record.level?.name ?? record.difficulty.name
    }
}

/// The unfinished games of every slot, in `UserDefaults`. Shared by all windows.
///
/// The board saves with every move, so the games already read are kept (`read`): a save encodes the game being
/// played and none of the others.
@MainActor enum SavedGames {
    /// v2: games saved as journals (`GameRecord.journal`).
    private static let key = "savedGames.v2"
    /// Saves from before the journal. Dropped, not converted (beta).
    private static let oldKeys = ["savedGames", "currentGame"]
    private static var defaults: UserDefaults { .standard }

    /// The stored data as last read or saved to, with its games and the JSON of those encoded since. Good for
    /// as long as `UserDefaults` holds that same data.
    private static var read: (data: Data, games: [String: SavedGame], json: [String: Data])?

    static func load() -> [String: SavedGame] {
        for k in oldKeys where defaults.object(forKey: k) != nil { defaults.removeObject(forKey: k) }
        guard let data = defaults.data(forKey: key) else { return [:] }
        if let read, read.data == data { return read.games }
        let entries: [String: Entry]
        do { entries = try JSONDecoder().decode([String: Entry].self, from: data) } catch {
            Metrics.report(SavedDataError(key, error))
            // The next save replaces it; keep a copy to recover from.
            defaults.set(data, forKey: key + ".unreadable")
            return [:]
        }
        let all = entries.compactMapValues(\.game)
        // One game this build can't read loses only that game, and only once.
        if let error = entries.values.lazy.compactMap(\.error).first {
            Metrics.report(SavedDataError(key, error))
            defaults.set(data, forKey: key + ".unreadable")
            store(all)
        }
        // Games of an older campaign's steps (`CampaignStep.retired`) are dropped.
        let moved = rekeyed(all.filter { $0.value.record.campaign?.step != .retired })
        if Set(moved.keys) != Set(all.keys) { store(moved) } else { read = (data, moved, [:]) }
        return moved
    }

    /// One slot's game, or why it couldn't be read.
    private struct Entry: Decodable {
        var game: SavedGame?
        var error: (any Error)?
        init(from decoder: any Decoder) {
            do { game = try SavedGame(from: decoder) } catch { self.error = error }
        }
    }

    /// Every game under its slot's current key. Free Play once kept one game per tier
    /// ("random.medium"); now each level has its own ("random.medium2"), so a tier's game moves to
    /// the level it was for, as does a game of a level since merged (`Level.init(stored:)`). Where two games land on one key, the more recently played stays.
    static func rekeyed(_ all: [String: SavedGame]) -> [String: SavedGame] {
        var out: [String: SavedGame] = [:]
        for s in all.values {
            let k = s.record.slot.key
            if let other = out[k], other.savedAt >= s.savedAt { continue }
            out[k] = s
        }
        return out
    }

    /// Saves every game as given. The next `load` reads them afresh, and so checks their keys.
    static func store(_ all: [String: SavedGame]) {
        write(all, [:])
        read = nil
    }

    /// Saves one slot's game, or clears the slot, and gives back every game.
    @discardableResult
    static func store(_ game: SavedGame?, in slot: String) -> [String: SavedGame] {
        var all = load(), json = read?.json ?? [:]
        all[slot] = game
        json[slot] = nil
        write(all, json)
        return all
    }

    /// Writes every game as one JSON object, encoding those `json` doesn't have yet.
    private static func write(_ all: [String: SavedGame], _ json: [String: Data]) {
        let encoder = JSONEncoder()
        var json = json, data = Data("{".utf8)
        for (slot, game) in all {
            guard let name = try? encoder.encode(slot), let body = json[slot] ?? (try? encoder.encode(game)) else { continue }
            json[slot] = body
            if data.count > 1 { data.append(UInt8(ascii: ",")) }
            data.append(name)
            data.append(UInt8(ascii: ":"))
            data.append(body)
        }
        data.append(UInt8(ascii: "}"))
        defaults.set(data, forKey: key)
        read = (data, all, json)
    }
}
