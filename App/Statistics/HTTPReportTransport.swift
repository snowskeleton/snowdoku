import Foundation

/// Posts gzipped batches to our report collector (reports.lyonslabs.net, a Cloudflare Worker that
/// stores them in D1; its source is github.com/snowskeleton/snowdoku-reports). No cookies, no cache, and
/// nothing in the request identifies the install.
struct HTTPReportTransport: ReportTransport {
    static let endpoint = URL(string: "https://reports.lyonslabs.net/v1/reports")!
    /// Not a secret (it ships in the app): the server only uses it to turn away casual scanners.
    static let clientHeader = ("X-Snowdoku-Client", "snowdoku-app-v1")

    struct ServerError: Error { var status: Int }

    private static let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.httpShouldSetCookies = false
        config.httpCookieAcceptPolicy = .never
        config.urlCache = nil
        config.timeoutIntervalForRequest = 30
        config.waitsForConnectivity = false
        return URLSession(configuration: config)
    }()

    func send(_ reports: [SolveReport]) async throws -> Set<UUID> {
        var request = URLRequest(url: Self.endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("gzip", forHTTPHeaderField: "Content-Encoding")
        request.setValue(Self.clientHeader.1, forHTTPHeaderField: Self.clientHeader.0)
        request.httpBody = try Gzip.compress(JSONEncoder().encode(reports))
        let (data, response) = try await Self.session.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        if status == 400 || status == 413 { throw ReportsRefused(status: status) }
        guard status == 200 else { throw ServerError(status: status) }
        return try Self.acknowledged(data)
    }

    /// The IDs a server answer lets the queue drop: `accepted` and the IDs in `rejected`.
    static func acknowledged(_ data: Data) throws -> Set<UUID> {
        struct Answer: Decodable {
            struct Rejection: Decodable { var id: String? }
            var accepted: [String]
            var rejected: [Rejection]
        }
        let answer = try JSONDecoder().decode(Answer.self, from: data)
        return Set((answer.accepted + answer.rejected.compactMap(\.id)).compactMap { UUID(uuidString: $0) })
    }
}
