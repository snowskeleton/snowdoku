import Foundation

/// Decodes saved collections an entry at a time, so one entry this build can't read (a technique
/// renamed or removed, a newer build's tier) loses only that entry, not the whole collection, and
/// gets reported (`SavedDataError`) instead of vanishing silently.
extension KeyedDecodingContainer {
    func decodeEach<T: Decodable>(_: [T].Type, forKey key: Key) throws -> [T] {
        guard contains(key), try !decodeNil(forKey: key) else { return [] }
        var list = try nestedUnkeyedContainer(forKey: key)
        return try list.decodeEach(T.self, label: key.stringValue)
    }

    func decodeEach<T: Decodable & Hashable>(_: Set<T>.Type, forKey key: Key) throws -> Set<T> {
        Set(try decodeEach([T].self, forKey: key))
    }

    /// A dictionary whose keys aren't strings or ints, which `JSONEncoder` saves as
    /// `[key, value, key, value, …]`.
    func decodeEach<DictKey: Decodable & Hashable, V: Decodable>(_: [DictKey: V].Type, forKey key: Key) throws -> [DictKey: V] {
        guard contains(key), try !decodeNil(forKey: key) else { return [:] }
        var list = try nestedUnkeyedContainer(forKey: key)
        var out: [DictKey: V] = [:]
        while !list.isAtEnd {
            let k: DictKey?
            do { k = try list.decode(DictKey.self) } catch {
                _ = try list.decode(Skipped.self)
                Metrics.report(SavedDataError("\(key.stringValue) key", error))
                k = nil
            }
            guard !list.isAtEnd else { break }
            do {
                let v = try list.decode(V.self)
                if let k { out[k] = v }
            } catch {
                _ = try list.decode(Skipped.self)
                Metrics.report(SavedDataError("\(key.stringValue) value", error))
            }
        }
        return out
    }
}

extension UnkeyedDecodingContainer {
    /// Every remaining entry that decodes; each one that doesn't is skipped and reported as `label`.
    mutating func decodeEach<T: Decodable>(_: T.Type, label: String) throws -> [T] {
        var out: [T] = []
        while !isAtEnd {
            do { out.append(try decode(T.self)) } catch {
                _ = try decode(Skipped.self)
                Metrics.report(SavedDataError("\(label)[\(out.count)]", error))
            }
        }
        return out
    }
}

/// A saved JSON array, read an entry at a time (`decodeEach`).
struct LenientArray<T: Decodable>: Decodable {
    var items: [T]
    init(from decoder: any Decoder) throws {
        var list = try decoder.unkeyedContainer()
        items = try list.decodeEach(T.self, label: String(describing: T.self))
    }
}

/// Reads past one entry of any shape.
private struct Skipped: Decodable {
    init(from decoder: any Decoder) throws {}
}
