import Foundation

/// Reads the report server's admin API (reports.lyonslabs.net/v1/admin) with `ReportAdmin`'s key.
struct ReportDataClient {
    static let base = URL(string: "https://reports.lyonslabs.net/v1/admin/")!

    let token: String

    struct ServerError: LocalizedError {
        var status: Int
        var errorDescription: String? { status == 401 ? "The server didn't accept the key." : "The server answered \(status)." }
    }

    private static let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.urlCache = nil
        config.timeoutIntervalForRequest = 30
        return URLSession(configuration: config)
    }()

    func stats(channel: ReportChannel) async throws -> ReportStats {
        try await get("stats", channel.query)
    }

    /// The latest reports by day.
    func recent(channel: ReportChannel, limit: Int = 100) async throws -> [ServerReport] {
        struct Page: Decodable { var reports: [ServerReport] }
        let page: Page = try await get("reports", channel.query + [URLQueryItem(name: "order", value: "recent"),
                                                                  URLQueryItem(name: "limit", value: String(limit))])
        return page.reports
    }

    func rejections() async throws -> [ReportRejection] {
        struct List: Decodable { var rejections: [ReportRejection] }
        let list: List = try await get("rejections", [])
        return list.rejections
    }

    func clearRejections() async throws {
        _ = try await send("DELETE", "rejections", [])
    }

    /// Gift links (`Gift`), newest first.
    func gifts() async throws -> [GiftLink] {
        struct List: Decodable { var gifts: [GiftLink] }
        let list: List = try await get("gifts", [])
        return list.gifts
    }

    /// A new gift link: forever, or through `expires` (YYYY-MM-DD, UTC); redeemed at most `maxRedeems` times (nil: no cap).
    func createGift(expires: String?, maxRedeems: Int?, note: String) async throws -> GiftLink {
        struct Body: Encodable { var expires: String?; var maxRedeems: Int?; var note: String }
        let body = Body(expires: expires, maxRedeems: maxRedeems, note: note)
        let data = try await send("POST", "gifts", [], body: try JSONEncoder().encode(body))
        return try JSONDecoder().decode(GiftLink.self, from: data)
    }

    func revokeGift(_ code: String) async throws {
        _ = try await send("DELETE", "gifts/\(code)", [])
    }

    private func get<T: Decodable>(_ path: String, _ query: [URLQueryItem]) async throws -> T {
        try JSONDecoder().decode(T.self, from: await send("GET", path, query))
    }

    private func send(_ method: String, _ path: String, _ query: [URLQueryItem], body: Data? = nil) async throws -> Data {
        var url = Self.base.appending(path: path)
        if !query.isEmpty { url.append(queryItems: query) }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        if let body {
            request.httpBody = body
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        let (data, response) = try await Self.session.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else { throw ServerError(status: status) }
        return data
    }
}
