import Foundation

/// Solve reports waiting to be uploaded, kept in a JSON file in Application Support.
/// `ReportUploader` posts `pending` and calls `remove` with the IDs the server acknowledged.
@MainActor
final class ReportQueue {
    /// Oldest reports are dropped beyond this, so an app that never uploads stays small.
    static let limit = 500

    private(set) var pending: [SolveReport] = []
    private let url: URL?

    init(directory: URL? = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first) {
        url = directory?.appending(path: "Snowdoku", directoryHint: .isDirectory).appending(path: "pending-reports.json")
        // No file is the usual case: nothing was left queued.
        if let url, let data = try? Data(contentsOf: url) {
            do { pending = try JSONDecoder().decode(LenientArray<SolveReport>.self, from: data).items } catch {
                Metrics.report(SavedDataError("pending-reports", error))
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

    /// The player turned sharing off.
    func removeAll() {
        guard !pending.isEmpty else { return }
        pending = []
        save()
    }

    private func save() {
        guard let url else { return }
        do {
            let data = try JSONEncoder().encode(pending)
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try data.write(to: url, options: .atomic)
        } catch {
            Metrics.report(SavedDataError("pending-reports", error))
        }
    }
}
