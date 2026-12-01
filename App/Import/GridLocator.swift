import CoreGraphics

/// Finds grids drawn straight on (screenshots, scans, a flattened page) from their lines: long horizontal
/// runs of ink with matching ends, a square's width apart. Vision's rectangle detector misses
/// small or faint grids that this catches; photos at an angle are left to Vision.
struct GridLocator {
    let width: Int, height: Int
    /// Ink, top row first.
    private let ink: [Bool]

    /// `gray` is `width` × `height`, top row first.
    init(gray: [UInt8], width: Int, height: Int) {
        self.width = width
        self.height = height
        var hist = [Int](repeating: 0, count: 256)
        for p in gray { hist[Int(p)] += 1 }
        let lo = GridScan.percentile(hist, 0.01), mid = GridScan.percentile(hist, 0.5), hi = GridScan.percentile(hist, 0.99)
        // Ink is whatever stands well apart from the background, on either side (dark mode).
        let darkInk = mid - lo >= hi - mid
        let step = max(30, abs(darkInk ? mid - lo : hi - mid) / 3)
        ink = gray.map { darkInk ? Int($0) < mid - step : Int($0) > mid + step }
    }

    /// A straight line of ink: row (or column) `at`, from `from` to `to`.
    struct Line { var at: Int; var from: Int; var to: Int }

    /// Grids found, as rectangles in pixels from the top left, best first. A grid is a set of
    /// horizontal lines with the same ends, evenly spaced about a ninth of their length apart;
    /// seven of the ten will do, since a screenshot may cut off an edge or draw the border in
    /// another color. The spacing is measured, not assumed, so a grid needn't be quite square
    /// (a photographed page, flattened).
    func grids() -> [CGRect] {
        let rows = lines(runs(horizontal: true, minLength: min(width, height) / 5))
        var found: [(rect: CGRect, hits: Int)] = []
        for anchor in rows {
            let w = anchor.to - anchor.from
            let tol = max(3, w / 60)
            let same = rows.filter { abs($0.from - anchor.from) <= tol * 2 && abs($0.to - anchor.to) <= tol * 2 }
            guard same.count >= 7 else { continue }
            let nominal = Double(w) / 9
            let gaps = zip(same, same.dropFirst()).map { Double($1.at - $0.at) }.filter { $0 > nominal * 0.75 && $0 < nominal * 1.35 }
            guard gaps.count >= 4 else { continue }
            let cell = gaps.sorted()[gaps.count / 2]
            // The anchor as the top line, or as the first line under a missing top.
            for k0 in 0...1 {
                let top = Double(anchor.at) - Double(k0) * cell
                guard top >= -Double(tol), top + 9 * cell <= Double(height + tol) else { continue }
                let hits = (0...9).filter { k in
                    same.contains { abs(Double($0.at) - (top + Double(k) * cell)) <= Double(tol) + cell * 0.06 }
                }.count
                guard hits >= 7 else { continue }
                let r = CGRect(x: Double(anchor.from), y: top, width: Double(w), height: 9 * cell)
                if let i = found.firstIndex(where: { abs($0.rect.minY - r.minY) < cell / 2 && abs($0.rect.minX - r.minX) < cell / 2 }) {
                    if hits > found[i].hits { found[i] = (r, hits) }
                } else {
                    found.append((r, hits))
                }
            }
        }
        return found.sorted { ($0.hits, $0.rect.width) > ($1.hits, $1.rect.width) }.map(\.rect)
    }

    /// Runs of ink at least `minLength` long along each row (or column), bridging gaps of a
    /// couple of pixels (anti-aliasing, a dashed line).
    private func runs(horizontal: Bool, minLength: Int) -> [Line] {
        let along = horizontal ? width : height, across = horizontal ? height : width
        var out: [Line] = []
        for a in 0..<across {
            var start = -1, lastInk = -10
            for i in 0..<along {
                let on = horizontal ? ink[a * width + i] : ink[i * width + a]
                if on {
                    if start < 0 || i - lastInk > 3 {
                        if start >= 0, lastInk - start + 1 >= minLength { out.append(Line(at: a, from: start, to: lastInk)) }
                        start = i
                    }
                    lastInk = i
                }
            }
            if start >= 0, lastInk - start + 1 >= minLength { out.append(Line(at: a, from: start, to: lastInk)) }
        }
        return out
    }

    /// Merges runs on neighboring rows with the same ends into one line (a thick line, or one
    /// drawn across pixel rows), in the middle of them.
    private func lines(_ runs: [Line]) -> [Line] {
        var lines: [(first: Int, last: Int, from: Int, to: Int)] = []
        for r in runs.sorted(by: { ($0.at, $0.from) < ($1.at, $1.from) }) {
            let tol = max(3, (r.to - r.from) / 50)
            if let i = lines.lastIndex(where: { r.at - $0.last <= 2 && abs($0.from - r.from) <= tol && abs($0.to - r.to) <= tol }) {
                lines[i].last = r.at
            } else {
                lines.append((r.at, r.at, r.from, r.to))
            }
        }
        return lines.map { Line(at: ($0.first + $0.last) / 2, from: $0.from, to: $0.to) }
    }
}
