import Foundation

/// A report (or whole request) the server turned away (`GET /v1/admin/rejections`).
struct ReportRejection: Decodable, Identifiable, Hashable {
    var reportId: String?
    var error: String
    var schema: Int?
    var appVersion: String?
    var platform: String?
    var channel: String?
    var day: String?
    var count: Int
    /// The start of the report as sent.
    var sample: String?

    /// The server's own key for it.
    var id: String { "\(reportId ?? "request")|\(error)|\(appVersion ?? "")" }
}
