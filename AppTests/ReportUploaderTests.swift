import Foundation
import Testing
import SudokuCore
@testable import Snowdoku

/// Solve-report uploads: batching, dropping what the server acknowledged, backoff, and the opt-out.
@MainActor @Suite struct ReportUploaderTests {
    /// Debug builds upload (the developer's own games, marked "debug"), but never from tests.
    @Test func testsNeverUpload() {
        #expect(!ReportUploader.buildSends)
    }

    /// Records each batch; answers with `acknowledge` (all by default) or throws while `failing`.
    @MainActor final class FakeTransport: ReportTransport {
        var batches: [[SolveReport]] = []
        var failing = false
        var acknowledge: ([SolveReport]) -> Set<UUID> = { Set($0.map(\.id)) }
        /// Turns batches away for good.
        var refuses: ([SolveReport]) -> Bool = { _ in false }
        /// Runs while a batch is on its way.
        var meanwhile: () -> Void = {}
        struct Down: Error {}

        func send(_ reports: [SolveReport]) async throws -> Set<UUID> {
            batches.append(reports)
            if failing { throw Down() }
            if refuses(reports) { throw ReportsRefused(status: 400) }
            meanwhile()
            return acknowledge(reports)
        }
    }

    let directory = FileManager.default.temporaryDirectory.appending(path: "ReportUploaderTests-\(UUID())")

    func report() -> SolveReport {
        SolveReport(id: UUID(), appVersion: "1", platform: "iOS", day: "2026-12-06", kind: .random,
                    puzzle: String(repeating: "0", count: 81), difficulty: .easy, hardest: .pointing,
                    seconds: 100, mistakes: 0, hintsUsed: 0,
                    moves: [TechniqueMove(technique: .nakedSingle, seconds: 3, at: 3, mistakes: 0, hintLevel: nil, applied: false)],
                    solverLevel: nil)
    }

    func uploader(_ transport: FakeTransport, reports n: Int, buildSends: Bool = true, allows: @escaping () -> Bool = { true },
                  now: @escaping () -> Date = Date.init) -> ReportUploader {
        let u = ReportUploader(queue: ReportQueue(directory: directory), transport: transport, buildSends: buildSends,
                               playerAllows: allows, now: now)
        for _ in 0..<n { u.enqueue(report()) }
        return u
    }

    @Test func sendsEverythingInBatchesAndDropsWhatWasAcknowledged() async {
        let t = FakeTransport()
        let u = uploader(t, reports: 120)
        let ids = u.queue.pending.map(\.id)
        await u.upload()
        #expect(t.batches.map(\.count) == [50, 50, 20])
        #expect(t.batches.flatMap { $0 }.map(\.id) == ids)
        #expect(u.queue.pending.isEmpty)
        #expect(ReportQueue(directory: directory).pending.isEmpty)
    }

    /// A rating given after the upload goes out as the same report again, with the rating.
    @Test func aLateRatingSendsTheReportAgain() async {
        let t = FakeTransport()
        let u = uploader(t, reports: 0)
        var r = report()
        u.enqueue(r)
        await u.upload()
        r.rating = 5
        u.enqueue(r)
        await u.upload()
        #expect(t.batches.map { $0.map(\.id) } == [[r.id], [r.id]])
        #expect(t.batches.map { $0.first?.rating } == [nil, 5])
        #expect(u.queue.pending.isEmpty)
    }

    /// A rating given while the report is on its way isn't dropped with it.
    @Test func aRatingDuringTheUploadIsSentToo() async {
        let t = FakeTransport()
        let u = uploader(t, reports: 0)
        var r = report()
        u.enqueue(r)
        r.rating = 4
        t.meanwhile = { [rated = r] in t.meanwhile = {}; u.enqueue(rated) }
        await u.upload()
        #expect(t.batches.map { $0.map(\.rating) } == [[nil], [4]])
        #expect(u.queue.pending.isEmpty)
    }

    /// A report the server can't take is found and dropped, and everything else goes through.
    @Test func aRefusedReportDoesntHoldUpTheRest() async {
        let t = FakeTransport()
        let u = uploader(t, reports: 60)
        let ids = u.queue.pending.map(\.id), bad = ids[7]
        t.refuses = { $0.contains { $0.id == bad } }
        await u.upload()
        #expect(u.queue.pending.isEmpty && u.failures == 0)
        let sent = t.batches.filter { !t.refuses($0) }.flatMap { $0 }.map(\.id)
        #expect(sent == ids.filter { $0 != bad })
    }

    /// A rating given before the upload replaces the pending report, so it's sent once.
    @Test func anEarlyRatingReplacesThePendingReport() async {
        let t = FakeTransport()
        let u = uploader(t, reports: 0, buildSends: true, allows: { true })
        var r = report()
        u.enqueue(r)
        r.rating = 2
        u.enqueue(r)
        #expect(u.queue.pending.map(\.rating) == [2])
        await u.upload()
        #expect(t.batches.map { $0.map(\.rating) } == [[2]])
    }

    @Test func keepsWhatTheServerDidNotAcknowledge() async {
        let t = FakeTransport()
        t.acknowledge = { Set($0.prefix(10).map(\.id)) }
        let u = uploader(t, reports: 60)
        let ids = u.queue.pending.map(\.id)
        await u.upload()
        // Each report is offered once per upload, so this doesn't loop.
        #expect(t.batches.map(\.count) == [50, 10])
        #expect(u.queue.pending.map(\.id) == Array(ids[10..<50]))
        // Kept on disk for the next try.
        #expect(ReportQueue(directory: directory).pending.count == 40)
    }

    @Test func backsOffAfterAFailure() async {
        let t = FakeTransport()
        t.failing = true
        var now = Date(timeIntervalSince1970: 1_000_000)
        let u = uploader(t, reports: 3, now: { now })
        await u.upload()
        #expect(t.batches.count == 1)
        #expect(u.queue.pending.count == 3)
        #expect(u.retryAfter == now.addingTimeInterval(60))

        now += 30
        await u.upload()
        #expect(t.batches.count == 1, "waits out the delay")

        now += 31
        await u.upload()
        #expect(t.batches.count == 2)
        #expect(u.failures == 2)
        #expect(u.retryAfter == now.addingTimeInterval(120))

        t.failing = false
        now += 120
        await u.upload()
        #expect(u.queue.pending.isEmpty)
        #expect(u.failures == 0)
        #expect(u.retryAfter == nil)
    }

    @Test func delayDoublesUpToSixHours() {
        #expect(ReportUploader.delay(afterFailures: 1) == 60)
        #expect(ReportUploader.delay(afterFailures: 2) == 120)
        #expect(ReportUploader.delay(afterFailures: 5) == 960)
        #expect(ReportUploader.delay(afterFailures: 30) == 6 * 3600)
    }

    @Test func buildsThatDontSendKeepTheQueue() async {
        let t = FakeTransport()
        let u = uploader(t, reports: 2, buildSends: false)
        await u.upload()
        #expect(t.batches.isEmpty)
        #expect(u.queue.pending.count == 2)
    }

    @Test func turningSharingOffEmptiesTheQueueAndQueuesNothing() async {
        let t = FakeTransport()
        var allows = true
        let u = uploader(t, reports: 2, allows: { allows })
        allows = false
        u.enqueue(report())
        #expect(u.queue.pending.count == 2)
        await u.upload()
        #expect(t.batches.isEmpty)
        #expect(u.queue.pending.isEmpty)
        #expect(ReportQueue(directory: directory).pending.isEmpty)
    }

    @Test func startingWithSharingOffClearsALeftoverQueue() {
        let t = FakeTransport()
        _ = uploader(t, reports: 2)
        let u = ReportUploader(queue: ReportQueue(directory: directory), transport: t, buildSends: true, playerAllows: { false })
        #expect(u.queue.pending.isEmpty)
    }

    @Test func readsTheServersAnswer() throws {
        let a = UUID(), b = UUID()
        let json = """
        {"accepted":["\(a.uuidString.lowercased())"],"stored":[],"duplicate":[],
         "rejected":[{"id":"\(b.uuidString)","error":"bad puzzle"},{"id":null,"error":"not an object"}]}
        """
        #expect(try HTTPReportTransport.acknowledged(Data(json.utf8)) == [a, b])
    }

    @Test func gzipIsValid() throws {
        #expect(Gzip.crc32(Data("123456789".utf8)) == 0xCBF4_3926)
        let text = Data(try JSONEncoder().encode(Array(repeating: report(), count: 20)))
        let gz = try Gzip.compress(text)
        #expect(gz.prefix(3) == Data([0x1f, 0x8b, 8]))
        #expect(gz.count < text.count / 2)
        let deflated = gz.dropFirst(10).dropLast(8)
        #expect(try (Data(deflated) as NSData).decompressed(using: .zlib) as Data == text)
        let trailer = [UInt8](gz.suffix(8))
        let crc = trailer[0..<4].enumerated().reduce(UInt32(0)) { $0 | UInt32($1.element) << (8 * $1.offset) }
        let size = trailer[4..<8].enumerated().reduce(UInt32(0)) { $0 | UInt32($1.element) << (8 * $1.offset) }
        #expect(crc == Gzip.crc32(text))
        #expect(size == UInt32(text.count))
    }
}
