import Foundation

/// Solve reports waiting to be uploaded, kept in a JSON file in Application Support. Nothing sends
/// them yet: when the server exists, an uploader posts `pending` and calls `remove` with the IDs
/// the server acknowledged. (It should also ask for consent first.)
@MainActor
final class ReportQueue {
    /// Oldest reports are dropped beyond this, so an app that never uploads stays small.
    static let limit = 500

    private(set) var pending: [SolveReport] = []
    private let url: URL?

    init(directory: URL? = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first) {
        url = directory?.appending(path: "Snowdoku", directoryHint: .isDirectory).appending(path: "pending-reports.json")
        // Reports once carried a random install ID; it's gone, and so is its key.
        UserDefaults.standard.removeObject(forKey: "installID")
        if let url, let data = try? Data(contentsOf: url) {
            if let reports = try? JSONDecoder().decode([SolveReport].self, from: data) {
                pending = reports
            } else {
                // Reports of an older schema (the first carried the install ID): dropped, not kept.
                try? FileManager.default.removeItem(at: url)
            }
        }
    }

    func enqueue(_ r: SolveReport) {
        pending.removeAll { $0.id == r.id }
        pending.append(r)
        if pending.count > Self.limit { pending.removeFirst(pending.count - Self.limit) }
        save()
    }

    /// Drops reports the server has stored.
    func remove(_ ids: Set<UUID>) {
        pending.removeAll { ids.contains($0.id) }
        save()
    }

    private func save() {
        guard let url, let data = try? JSONEncoder().encode(pending) else { return }
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: url, options: .atomic)
    }
}
