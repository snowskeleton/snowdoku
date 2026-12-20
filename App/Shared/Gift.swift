import Foundation

/// A gift link: no ads, with no Snowdoku Plus subscription. The developer makes the links (Settings → Gift Links,
/// on devices with `ReportAdmin`'s key) and the report server checks them (`/v1/gifts`). Nothing in the app
/// mentions gifts to players: a link opens the app, the gift is taken, and one alert says so.
///
/// A link is `https://reports.lyonslabs.net/gift/<code>` (a universal link) or `snowdoku://gift/<code>` (the
/// button on the server's page for that link). A gift lasts forever or through its last day (UTC). The app checks
/// it with the server about once a day, so a revoked gift ends; offline, the remembered gift stands until its day.
/// A link may cap how many times it's taken: only a redeem (opening a link this device doesn't already hold) counts,
/// never the daily checks.
@MainActor @Observable
final class Gift {
    static let shared = Gift()

    struct Grant: Codable, Equatable {
        var code: String
        /// The last UTC day it works, YYYY-MM-DD; nil for forever.
        var expires: String?
    }

    /// What the app shows once, after opening a link.
    struct Notice: Identifiable, Equatable {
        let id = UUID()
        var title: String
        var message: String
    }

    private(set) var grant: Grant?
    var notice: Notice?

    /// No ads: a gift that hasn't run out.
    var isActive: Bool { grant.map { Self.isCurrent($0) } ?? false }

    private static let grantKey = "giftGrant"
    private static let checkedKey = "giftChecked"
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        grant = defaults.data(forKey: Self.grantKey).flatMap { try? JSONDecoder().decode(Grant.self, from: $0) }
    }

    /// Tests never reach the server.
    private static var isTesting: Bool {
        let env = ProcessInfo.processInfo.environment
        return env["XCTestConfigurationFilePath"] != nil || env["SNOWDOKU_NO_ANIMATIONS"] != nil
    }

    // MARK: Links

    nonisolated private static let alphabet = Set("23456789abcdefghjkmnpqrstuvwxyz")

    /// The code in a gift link, or nil if the URL isn't one.
    nonisolated static func code(from url: URL) -> String? {
        let parts: [String]
        switch url.scheme?.lowercased() {
        case "snowdoku" where url.host?.lowercased() == "gift":
            parts = url.pathComponents.filter { $0 != "/" }
        case "https", "http":
            let path = url.pathComponents.filter { $0 != "/" }
            guard path.first == "gift" else { return nil }
            parts = Array(path.dropFirst())
        default:
            return nil
        }
        guard parts.count == 1 else { return nil }
        let code = parts[0].lowercased()
        return code.count == 16 && code.allSatisfy(alphabet.contains) ? code : nil
    }

    nonisolated static func day(_ date: Date) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
    }

    nonisolated static func isCurrent(_ grant: Grant, now: Date = .now) -> Bool {
        guard let expires = grant.expires else { return true }
        return day(now) <= expires
    }

    // MARK: Taking and checking

    /// Opens a link: returns false if the URL isn't a gift link, so others can handle it.
    @discardableResult
    func open(_ url: URL) -> Bool {
        guard let code = Self.code(from: url) else { return false }
        if let grant, grant.code == code, isActive {
            // Already this device's gift: say so again, without taking another of the link's uses.
            notice = Self.granted(grant)
        } else {
            Task { await redeem(code) }
        }
        return true
    }

    enum Answer: Equatable {
        case granted(Grant)
        /// Unknown, expired or revoked: the server's `error`.
        case refused(String)
    }

    func redeem(_ code: String) async {
        do {
            apply(try await Self.ask(code: code, redeem: true), code: code, announce: true)
        } catch {
            notice = Notice(title: "No Connection", message: "Open the link again when you're online.")
        }
    }

    /// At launch: checks a remembered gift with the server, at most once a day.
    func refresh(now: Date = .now) async {
        guard let grant, !Self.isTesting else { return }
        let last = defaults.object(forKey: Self.checkedKey) as? Date ?? .distantPast
        guard now.timeIntervalSince(last) > 20 * 3600 else { return }
        guard let answer = try? await Self.ask(code: grant.code, redeem: false) else { return }
        apply(answer, code: grant.code, announce: false)
    }

    /// Takes the server's answer about `code`.
    func apply(_ answer: Answer, code: String, announce: Bool, now: Date = .now) {
        defaults.set(now, forKey: Self.checkedKey)
        switch answer {
        case .granted(let new):
            save(new)
            if announce { notice = Self.granted(new) }
        case .refused(let why):
            // A refusal for some other code (a second link that doesn't work) leaves a working gift alone.
            if grant?.code == code { save(nil) }
            if announce {
                let title = switch why {
                case "expired": "Gift Expired"
                case "revoked": "Gift Ended"
                case "used up": "Link Used Up"
                default: "Link Not Valid"
                }
                notice = Notice(title: title, message: "")
            }
        }
    }

    private static func granted(_ grant: Grant) -> Notice {
        Notice(title: "Ads Removed", message: grant.expires.map { "Until \(longDay($0))." } ?? "For good.")
    }

    private func save(_ new: Grant?) {
        grant = new
        if let new, let data = try? JSONEncoder().encode(new) {
            defaults.set(data, forKey: Self.grantKey)
        } else {
            defaults.removeObject(forKey: Self.grantKey)
        }
    }

    private static func longDay(_ day: String) -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.timeZone = TimeZone(identifier: "UTC")
        guard let date = f.date(from: day) else { return day }
        return date.formatted(Date.FormatStyle(date: .long, time: .omitted, timeZone: TimeZone(identifier: "UTC")!))
    }

    // MARK: Server

    static let base = URL(string: "https://reports.lyonslabs.net/v1/gifts/")!

    private static let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.urlCache = nil
        config.timeoutIntervalForRequest = 20
        return URLSession(configuration: config)
    }()

    /// Throws when the server can't be reached or answers something unexpected.
    private static func ask(code: String, redeem: Bool) async throws -> Answer {
        var request = URLRequest(url: base.appending(path: redeem ? "\(code)/redeem" : code))
        request.httpMethod = redeem ? "POST" : "GET"
        request.setValue(HTTPReportTransport.clientHeader.1, forHTTPHeaderField: HTTPReportTransport.clientHeader.0)
        let (data, response) = try await session.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        switch status {
        case 200:
            struct Body: Decodable { var code: String; var expires: String? }
            let body = try JSONDecoder().decode(Body.self, from: data)
            return .granted(Grant(code: body.code, expires: body.expires))
        case 404, 410:
            struct Body: Decodable { var error: String }
            return .refused((try? JSONDecoder().decode(Body.self, from: data))?.error ?? "unknown")
        default:
            throw URLError(.badServerResponse)
        }
    }
}
