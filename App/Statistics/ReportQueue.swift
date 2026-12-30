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

    /// Drops the reports of `sent` the server is done with (`ids`). One that changed since it was sent (a rating
    /// given meanwhile) stays, to go again.
    func remove(_ ids: Set<UUID>, sent: [SolveReport]) {
        let done = Dictionary(sent.filter { ids.contains($0.id) }.map { ($0.id, $0) }) { $1 }
        pending.removeAll { done[$0.id] == $0 }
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
