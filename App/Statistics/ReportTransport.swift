import Foundation

/// Sends one batch of solve reports and answers with the IDs the queue may drop: those the server
/// stored (now or before) and those it rejected as malformed, which sending again won't fix.
/// Throws when the batch should be retried later.
@MainActor
protocol ReportTransport {
    func send(_ reports: [SolveReport]) async throws -> Set<UUID>
}
