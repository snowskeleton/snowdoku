import Foundation

/// Sends one batch of solve reports and answers with the IDs the queue may drop: those the server
/// stored (now or before) and those it rejected as malformed, which sending again won't fix.
/// Throws when the batch should be retried later, or `ReportsRefused` when sending it again won't help.
/// The server turned a whole batch away: too large, or not something it can read.
struct ReportsRefused: Error { var status: Int }

@MainActor
protocol ReportTransport {
    func send(_ reports: [SolveReport]) async throws -> Set<UUID>
}
