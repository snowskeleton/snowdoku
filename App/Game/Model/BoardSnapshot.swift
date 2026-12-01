import Foundation
import SudokuCore

/// The board as one undo step saw it: values, notes, how each cell draws its notes, and every
/// note each cell has had (`Game.everNoted`, so undoing a filled-in note can fill it again).
/// Saved with an unfinished game (`GameRecord.undo`), so it's encoded compactly: the values as
/// an 81-digit string and the notes as raw bytes (base64 in JSON), about 350 bytes a step.
struct BoardSnapshot: Codable {
    var values: [UInt8]
    var notes: [DigitMask]
    var centered: CellSet
    var auto: CellSet
    /// Missing in snapshots saved before it was kept.
    var everNoted: [DigitMask]?
    /// The notes Fill added that the player hasn't touched since (`Game.filledNotes`).
    /// Missing in snapshots saved before it was kept, and when there are none.
    var filled: [DigitMask]?
    /// The notes the last Unfill took out, for Fill to put back (`Game.unfilledNotes`).
    var unfilled: [DigitMask]?

    init(values: [UInt8], notes: [DigitMask], centered: CellSet, auto: CellSet, everNoted: [DigitMask], filled: [DigitMask], unfilled: [DigitMask]) {
        self.values = values
        self.notes = notes
        self.centered = centered
        self.auto = auto
        self.everNoted = everNoted
        self.filled = filled.contains { $0 != 0 } ? filled : nil
        self.unfilled = unfilled.contains { $0 != 0 } ? unfilled : nil
    }

    private enum CodingKeys: String, CodingKey { case v, n, c, a, e, f, u }

    private static func bytes(_ masks: [DigitMask]) -> Data { Data(masks.flatMap { [UInt8($0 & 0xFF), UInt8($0 >> 8)] }) }
    private static func masks(_ d: Data) -> [DigitMask] { (0..<81).map { DigitMask(d[2 * $0]) | DigitMask(d[2 * $0 + 1]) << 8 } }

    init(from decoder: Decoder) throws {
        let k = try decoder.container(keyedBy: CodingKeys.self)
        let v = try k.decode(String.self, forKey: .v)
        let n = try k.decode(Data.self, forKey: .n)
        guard v.utf8.count == 81, n.count == 162 else {
            throw DecodingError.dataCorruptedError(forKey: .v, in: k, debugDescription: "not a board")
        }
        values = v.utf8.map { $0 &- 48 }
        notes = Self.masks(n)
        centered = try k.decode(CellSet.self, forKey: .c)
        auto = try k.decode(CellSet.self, forKey: .a)
        if let e = try k.decodeIfPresent(Data.self, forKey: .e), e.count == 162 { everNoted = Self.masks(e) }
        if let f = try k.decodeIfPresent(Data.self, forKey: .f), f.count == 162 { filled = Self.masks(f) }
        if let u = try k.decodeIfPresent(Data.self, forKey: .u), u.count == 162 { unfilled = Self.masks(u) }
    }

    func encode(to encoder: Encoder) throws {
        var k = encoder.container(keyedBy: CodingKeys.self)
        try k.encode(String(decoding: values.map { $0 + 48 }, as: UTF8.self), forKey: .v)
        try k.encode(Self.bytes(notes), forKey: .n)
        try k.encode(centered, forKey: .c)
        try k.encode(auto, forKey: .a)
        try k.encodeIfPresent(everNoted.map(Self.bytes), forKey: .e)
        try k.encodeIfPresent(filled.map(Self.bytes), forKey: .f)
        try k.encodeIfPresent(unfilled.map(Self.bytes), forKey: .u)
    }
}
