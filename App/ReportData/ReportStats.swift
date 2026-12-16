import Foundation

/// The server's summary (`GET /v1/admin/stats`).
struct ReportStats: Decodable {
    struct Tally: Decodable, Identifiable {
        var label: String?
        var count: Int
        var id: String { label ?? "" }
    }

    struct DifficultyRow: Decodable, Identifiable {
        var difficulty: Int
        var count: Int
        var avgSeconds: Double?
        var avgMistakes: Double?
        var avgHints: Double?
        var avgRating: Double?
        var id: Int { difficulty }
    }

    struct Rejections: Decodable {
        var total: Int
        var distinct: Int
    }

    var total: Int
    var rated: Int
    var avgRating: Double?
    var avgSeconds: Double?
    var firstDay: String?
    var lastDay: String?
    var ratings: [Tally]
    var channels: [Tally]
    var versions: [Tally]
    var platforms: [Tally]
    var kinds: [Tally]
    var difficulties: [DifficultyRow]
    var days: [Tally]
    var hardest: [Tally]
    var rejections: Rejections

    private enum CodingKeys: String, CodingKey {
        case total, rated, avgRating, avgSeconds, firstDay, lastDay, ratings, channels, versions, platforms, kinds,
             difficulties, days, hardest, rejections
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        total = try c.decode(Int.self, forKey: .total)
        rated = try c.decode(Int.self, forKey: .rated)
        avgRating = try c.decodeIfPresent(Double.self, forKey: .avgRating)
        avgSeconds = try c.decodeIfPresent(Double.self, forKey: .avgSeconds)
        firstDay = try c.decodeIfPresent(String.self, forKey: .firstDay)
        lastDay = try c.decodeIfPresent(String.self, forKey: .lastDay)
        // Each list names its label differently ("rating", "channel", "appVersion", …).
        func tallies(_ key: CodingKeys, _ label: String) throws -> [Tally] {
            try c.decode([[String: TallyValue]].self, forKey: key).map {
                Tally(label: $0[label]?.text, count: $0["count"]?.number ?? 0)
            }
        }
        ratings = try tallies(.ratings, "rating")
        channels = try tallies(.channels, "channel")
        versions = try tallies(.versions, "appVersion")
        platforms = try tallies(.platforms, "platform")
        kinds = try tallies(.kinds, "kind")
        days = try tallies(.days, "day")
        hardest = try tallies(.hardest, "technique")
        difficulties = try c.decode([DifficultyRow].self, forKey: .difficulties)
        rejections = try c.decode(Rejections.self, forKey: .rejections)
    }

    /// A tally's label or count: a string, a number, or null.
    private enum TallyValue: Decodable {
        case text(String), number(Int), null

        init(from decoder: Decoder) throws {
            let c = try decoder.singleValueContainer()
            if c.decodeNil() { self = .null }
            else if let n = try? c.decode(Int.self) { self = .number(n) }
            else { self = .text(try c.decode(String.self)) }
        }

        var text: String? {
            switch self {
            case .text(let s): s
            case .number(let n): String(n)
            case .null: nil
            }
        }

        var number: Int? { if case .number(let n) = self { n } else { nil } }
    }
}
