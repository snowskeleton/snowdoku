import Foundation
#if os(iOS)
import UIKit
#endif

/// Uploads the queued solve reports (`ReportQueue`) in batches after each recorded game, when the
/// app goes to the background and at launch, and drops the ones the server acknowledged. After a
/// failure it waits (a minute, doubling up to six hours) before trying again.
///
/// Every build uploads, Debug included (the developer plays Debug builds and wants those reports;
/// they're marked `channel: "debug"`), except tests, UI tests and the simulator (`buildSends`). When
/// the player turns off Settings → Analytics the queue is emptied and nothing more is queued.
@MainActor
final class ReportUploader {
    static let shared = ReportUploader(queue: ReportQueue(), transport: HTTPReportTransport(),
                                       buildSends: buildSends, playerAllows: { Metrics.playerAllows })

    /// Not in tests or UI tests (their games aren't real), nor on the simulator unless launched with
    /// `-sendReports` (to try uploading).
    static let buildSends: Bool = {
        let env = ProcessInfo.processInfo.environment
        if env["XCTestConfigurationFilePath"] != nil || env["SNOWDOKU_NO_ANIMATIONS"] != nil { return false }
        #if targetEnvironment(simulator)
        return ProcessInfo.processInfo.arguments.contains("-sendReports")
        #else
        return true
        #endif
    }()

    static let batchSize = 50
    static let firstRetry: TimeInterval = 60
    static let longestRetry: TimeInterval = 6 * 3600

    let queue: ReportQueue
    private let transport: any ReportTransport
    private let buildSends: Bool
    private let playerAllows: () -> Bool
    private let now: () -> Date

    private(set) var failures = 0
    /// No upload before this, after a failure.
    private(set) var retryAfter: Date?
    private var uploading = false

    init(queue: ReportQueue, transport: any ReportTransport, buildSends: Bool, playerAllows: @escaping () -> Bool,
         now: @escaping () -> Date = Date.init) {
        self.queue = queue
        self.transport = transport
        self.buildSends = buildSends
        self.playerAllows = playerAllows
        self.now = now
        if !playerAllows() { queue.removeAll() }
    }

    /// Queues a finished game's report, unless the player turned sharing off.
    func enqueue(_ r: SolveReport) {
        guard playerAllows() else { return }
        queue.enqueue(r)
    }

    /// The player turned sharing off: forget everything queued.
    func discardAll() { queue.removeAll() }

    /// Sends everything pending, a batch at a time, stopping at the first failure. Each report is
    /// tried at most once per call (again if it changed meanwhile), so a server that acknowledges nothing
    /// can't loop it. A batch the server refuses outright is sent again in halves, down to the report it's
    /// about, which is dropped: it would hold up everything after it.
    func upload() async {
        guard playerAllows() else { queue.removeAll(); return }
        guard buildSends, !uploading, retryAfter.map({ now() >= $0 }) ?? true else { return }
        uploading = true
        defer { uploading = false }
        var tried: [UUID: SolveReport] = [:]
        var size = Self.batchSize
        while playerAllows() {
            let batch = Array(queue.pending.lazy.filter { tried[$0.id] != $0 }.prefix(size))
            guard !batch.isEmpty else { return }
            do {
                let done = try await transport.send(batch)
                for r in batch { tried[r.id] = r }
                queue.remove(done, sent: batch)
                failures = 0
                retryAfter = nil
            } catch is ReportsRefused {
                if batch.count > 1 { size = batch.count / 2 } else { queue.remove([batch[0].id], sent: batch) }
            } catch {
                failures += 1
                retryAfter = now().addingTimeInterval(Self.delay(afterFailures: failures))
                return
            }
        }
        queue.removeAll()
    }

    static func delay(afterFailures n: Int) -> TimeInterval {
        min(firstRetry * pow(2, Double(max(n, 1) - 1)), longestRetry)
    }

    /// `upload`, with time to finish after the app leaves the screen.
    func uploadInBackground() {
        #if os(iOS)
        let task = BackgroundTask()
        task.id = UIApplication.shared.beginBackgroundTask(withName: "Solve reports") { task.end() }
        Task {
            await upload()
            task.end()
        }
        #else
        Task { await upload() }
        #endif
    }

    #if os(iOS)
    @MainActor private final class BackgroundTask {
        var id = UIBackgroundTaskIdentifier.invalid
        func end() {
            guard id != .invalid else { return }
            UIApplication.shared.endBackgroundTask(id)
            id = .invalid
        }
    }
    #endif
}
