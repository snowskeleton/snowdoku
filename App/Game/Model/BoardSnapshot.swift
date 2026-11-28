import Foundation
import SudokuCore

/// The board as one undo step saw it: values, notes and how each cell draws its notes.
/// Saved with an unfinished game (`GameRecord.undo`), so it's encoded compactly: the values as
/// an 81-digit string and the notes as raw bytes (base64 in JSON), about 350 bytes a step.
struct BoardSnapshot: Codable {
    var values: [UInt8]
    var notes: [DigitMask]
    var centered: CellSet
    var auto: CellSet

    init(values: [UInt8], notes: [DigitMask], centered: CellSet, auto: CellSet) {
        self.values = values
        self.notes = notes
        self.centered = centered
        self.auto = auto
    }

    private enum CodingKeys: String, CodingKey { case v, n, c, a }

    init(from decoder: Decoder) throws {
        let k = try decoder.container(keyedBy: CodingKeys.self)
        let v = try k.decode(String.self, forKey: .v)
        let n = try k.decode(Data.self, forKey: .n)
        guard v.utf8.count == 81, n.count == 162 else {
            throw DecodingError.dataCorruptedError(forKey: .v, in: k, debugDescription: "not a board")
        }
        values = v.utf8.map { $0 &- 48 }
        notes = (0..<81).map { DigitMask(n[2 * $0]) | DigitMask(n[2 * $0 + 1]) << 8 }
        centered = try k.decode(CellSet.self, forKey: .c)
        auto = try k.decode(CellSet.self, forKey: .a)
    }

    func encode(to encoder: Encoder) throws {
        var k = encoder.container(keyedBy: CodingKeys.self)
        try k.encode(String(decoding: values.map { $0 + 48 }, as: UTF8.self), forKey: .v)
        try k.encode(Data(notes.flatMap { [UInt8($0 & 0xFF), UInt8($0 >> 8)] }), forKey: .n)
        try k.encode(centered, forKey: .c)
        try k.encode(auto, forKey: .a)
    }
}
