import Foundation

/// A puzzle bank file (`BankedPuzzle`'s format) read without parsing it: one pass over its bytes
/// notes where each line starts and its level, worked out from the line's total score and technique
/// level alone, and a puzzle is parsed only when it's asked for. Same puzzles, in the same order, as
/// `BankedPuzzle.parse`, so the same dailies; a malformed line the pass can't tell apart reads as nil.
public struct BankIndex: Sendable {
    private let data: Data
    /// Where each level's lines start, in file order.
    private let starts: [Level: [Int]]

    public init(data: Data) {
        self.data = data
        var starts: [Level: [Int]] = [:]
        data.withUnsafeBytes { (raw: UnsafeRawBufferPointer) in
            let b = raw.bindMemory(to: UInt8.self)
            var i = 0
            while i < b.count {
                var end = i
                while end < b.count && b[end] != UInt8(ascii: "\n") { end += 1 }
                if let level = Self.level(b, i, end) { starts[level, default: []].append(i) }
                i = end + 1
            }
        }
        self.starts = starts
    }

    /// A line's level, from its third field (the total score) and its sixth (the technique level).
    /// Nil unless it has exactly six fields and both read.
    private static func level(_ b: UnsafeBufferPointer<UInt8>, _ start: Int, _ end: Int) -> Level? {
        var tabs: [Int] = []
        tabs.reserveCapacity(5)
        for j in start..<end where b[j] == UInt8(ascii: "\t") {
            tabs.append(j)
            if tabs.count > 5 { return nil }
        }
        guard tabs.count == 5 else { return nil }
        var total = 0
        let digits = (tabs[1] + 1)..<tabs[2]
        guard !digits.isEmpty, digits.count < 10 else { return nil }
        for j in digits {
            let d = Int(b[j]) - Int(UInt8(ascii: "0"))
            guard (0...9).contains(d) else { return nil }
            total = total * 10 + d
        }
        let name = String(decoding: UnsafeBufferPointer(rebasing: b[(tabs[4] + 1)..<end]), as: UTF8.self)
        guard let techniqueLevel = Level(rawValue: name) else { return nil }
        return Rating.level(techniqueLevel: techniqueLevel, totalScore: total)
    }

    public func count(_ l: Level) -> Int { starts[l]?.count ?? 0 }
    public func count(_ d: Difficulty) -> Int { Level.levels(in: d).reduce(0) { $0 + count($1) } }

    /// The level's nth puzzle, in bank order.
    public func puzzle(_ l: Level, _ n: Int) -> BankedPuzzle? {
        guard let s = starts[l], s.indices.contains(n) else { return nil }
        let start = s[n]
        let end = data[start...].firstIndex(of: UInt8(ascii: "\n")) ?? data.endIndex
        return BankedPuzzle(line: Substring(String(decoding: data[start..<end], as: UTF8.self)))
    }

    /// A random puzzle of the level.
    public func random(_ l: Level, using rng: inout some RandomNumberGenerator) -> BankedPuzzle? {
        let n = count(l)
        return n > 0 ? puzzle(l, Int.random(in: 0..<n, using: &rng)) : nil
    }

    /// The daily puzzle of a tier for a day's seed, as `Daily.pick(from:difficulty:seed:)` picks it
    /// from the parsed bank.
    public func daily(_ d: Difficulty, seed: UInt64) -> GeneratedPuzzle? {
        Daily.pick(difficulty: d, seed: seed, count: count, puzzle: puzzle)
    }
}
