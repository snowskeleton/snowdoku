import Foundation

/// A gift link as the report server's admin API lists it (`GET /v1/admin/gifts`).
struct GiftLink: Decodable, Identifiable, Hashable {
    var code: String
    var url: URL
    var note: String?
    var created: String
    /// The last UTC day it works; nil for forever.
    var expires: String?
    var revoked: Bool
    var redeemed: Int
    /// How many times it may be redeemed; nil for no cap.
    var maxRedeems: Int?

    var id: String { code }

    var isExpired: Bool { expires.map { Gift.day(.now) > $0 } ?? false }
    var isUsedUp: Bool { maxRedeems.map { redeemed >= $0 } ?? false }
}
