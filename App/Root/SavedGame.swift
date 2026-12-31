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
enum SavedGames {
    /// v2: games saved as journals (`GameRecord.journal`).
    private static let key = "savedGames.v2"
    /// Saves from before the journal. Dropped, not converted (beta).
    private static let oldKeys = ["savedGames", "currentGame"]
    private static var defaults: UserDefaults { .standard }

    static func load() -> [String: SavedGame] {
        for k in oldKeys where defaults.object(forKey: k) != nil { defaults.removeObject(forKey: k) }
        guard let data = defaults.data(forKey: key) else { return [:] }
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
        if Set(moved.keys) != Set(all.keys) { store(moved) }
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
    /// the level it was for. Where two games land on one key, the more recently played stays.
    static func rekeyed(_ all: [String: SavedGame]) -> [String: SavedGame] {
        var out: [String: SavedGame] = [:]
        for s in all.values {
            let k = s.record.slot.key
            if let other = out[k], other.savedAt >= s.savedAt { continue }
            out[k] = s
        }
        return out
    }

    static func store(_ all: [String: SavedGame]) {
        if let data = try? JSONEncoder().encode(all) { defaults.set(data, forKey: key) }
    }
}
