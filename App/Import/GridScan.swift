import CoreGraphics

/// A straightened grid's pixels, analyzed: where its lines really are, and what each cell holds.
/// Digits are told from notes by size, which Vision can't do.
struct GridScan {
    /// What a cell holds.
    enum Content: Equatable {
        case empty
        /// Small marks only: another app's notes, which the import leaves out.
        case notes
        /// One mark big enough to be a digit, with its box in pixels.
        case glyph(Box)
    }

    struct Box: Equatable {
        var x0, y0, x1, y1: Int
        var width: Int { x1 - x0 + 1 }
        var height: Int { y1 - y0 + 1 }
        func union(_ o: Box) -> Box { Box(x0: min(x0, o.x0), y0: min(y0, o.y0), x1: max(x1, o.x1), y1: max(y1, o.y1)) }
        func overlaps(_ o: Box, margin: Int) -> Bool {
            x0 - margin <= o.x1 && o.x0 <= x1 + margin && y0 - margin <= o.y1 && o.y0 <= y1 + margin
        }
    }

    let side: Int
    /// Gray, dark on light, each cell's paper evened out to white and the grid lines erased.
    private(set) var px: [UInt8]
    /// The grid lines' positions, left to right and top to bottom (ten each).
    private(set) var xs: [Int] = []
    private(set) var ys: [Int] = []
    /// How many of the twenty lines were found where a grid's lines should be: near 20 for a
    /// real grid, low for a crop that isn't one.
    private(set) var gridness = 0
    private(set) var cells: [Content] = []
    /// The share of each digit's ink that is colored rather than gray, in the photo.
    private(set) var color: [Double] = Array(repeating: 0, count: 81)
    /// Where the grid's outer corners really are in this crop, when they're measurably off its
    /// corners (the crop was a little crooked): top left, top right, bottom right, bottom left,
    /// in pixels from the top left.
    private(set) var corners: [CGPoint]?

    /// Analyzes a straightened grid: `gray` and `rgba` are the same `side` × `side` image, top row first.
    init(gray: [UInt8], rgba: [UInt8]?, side: Int) {
        self.side = side
        px = gray
        let cell = side / 9
        darkOnLight()
        let original = px
        // Roughly, by ninths of the crop, to find the lines; then exactly, cell by cell between them.
        evenOutPaper(xs: (0...9).map { $0 * cell }, ys: (0...9).map { $0 * cell })
        (xs, ys, gridness) = findLines(cell: cell)
        if gridness >= 12 { corners = measureCorners(cell: cell) }
        px = original
        evenOutPaper(xs: xs, ys: ys)
        let bands = eraseLines()
        cells = (0..<81).map { classify($0, bands: bands) }
        if let rgba { measureColor(rgba) }
    }

    // MARK: Cleaning

    /// Inverts light-on-dark grids (dark mode): the paper is most of the grid, so it sits nearer
    /// whichever end of the range the digits don't.
    private mutating func darkOnLight() {
        let h = histogram(px)
        let lo = Self.percentile(h, 0.02), mid = Self.percentile(h, 0.5), hi = Self.percentile(h, 0.98)
        if mid - lo < hi - mid { for i in px.indices { px[i] = 255 - px[i] } }
    }

    /// Scales each cell (between the given lines) so its paper is white, evening out shadows and
    /// tinted cells (another app's selection and highlights). Whatever lies outside the grid goes white.
    private mutating func evenOutPaper(xs: [Int], ys: [Int]) {
        let xs = xs.map { min(max($0, 0), side) }, ys = ys.map { min(max($0, 0), side) }
        for r in 0..<9 {
            for c in 0..<9 where xs[c] < xs[c + 1] && ys[r] < ys[r + 1] {
                var h = [Int](repeating: 0, count: 256)
                for y in ys[r]..<ys[r + 1] { for x in xs[c]..<xs[c + 1] { h[Int(px[y * side + x])] += 1 } }
                let paper = max(Self.percentile(h, 0.8), 1)
                for y in ys[r]..<ys[r + 1] {
                    for x in xs[c]..<xs[c + 1] {
                        let i = y * side + x
                        px[i] = UInt8(min(255, Int(px[i]) * 255 / paper))
                    }
                }
            }
        }
        for y in 0..<side {
            for x in 0..<side where y < ys[0] || y >= ys[9] || x < xs[0] || x >= xs[9] { px[y * side + x] = 255 }
        }
    }

    /// How dark a pixel must be to count toward a line: faint enough for a 25% gray hairline.
    private static let lineInk: UInt8 = 225

    /// The share of row `i` (or column, with `horizontal` false) from `a` to `b` that's inked:
    /// near 1 on a grid line, which runs all the way across however faint it is, and well under
    /// on rows through digits, whose strokes are short.
    private func coverage(_ i: Int, horizontal: Bool, from a: Int = 0, to b: Int? = nil) -> Double {
        let b = b ?? side
        var n = 0
        if horizontal { for j in a..<b where px[i * side + j] < Self.lineInk { n += 1 } }
        else { for j in a..<b where px[j * side + i] < Self.lineInk { n += 1 } }
        return Double(n) / Double(max(b - a, 1))
    }

    /// Finds the two border lines (the crop may run a little past them), then each line between
    /// them near where even spacing puts it. Returns the columns' and rows' positions, and how
    /// many of the twenty lines were really there.
    private func findLines(cell: Int) -> ([Int], [Int], Int) {
        var found = 0
        func lines(horizontal: Bool) -> [Int] {
            let evenly = (0...9).map { min($0 * cell, side - 1) }
            let profile = (0..<side).map { coverage($0, horizontal: horizontal) }
            // The outermost pixels are resampling leftovers, not lines.
            func strongest(_ lo: Int, _ hi: Int) -> (at: Int, value: Double) {
                var best = max(3, lo), peak = -1.0
                for i in max(3, lo)...max(max(3, lo), min(side - 4, hi)) where profile[i] > peak { peak = profile[i]; best = i }
                return (best, peak)
            }
            let first = strongest(0, cell * 2 / 5), last = strongest(side - cell * 2 / 5, side)
            let a = first.value > 0.5 ? Double(first.at) : 0
            let b = last.value > 0.5 ? Double(last.at) : Double(side - 1)
            let step = (b - a) / 9
            guard step > Double(cell) * 0.7 else { return evenly }
            var at: [Int] = []
            for k in 0...9 {
                let expected = Int(a + Double(k) * step)
                let s = k == 0 ? first : k == 9 ? last : strongest(expected - Int(step / 4), expected + Int(step / 4))
                if s.value > 0.5 { found += 1; at.append(s.at) } else { at.append(min(expected, side - 1)) }
            }
            // Lines out of order, or spaced far from evenly, mean a misfind.
            for k in 1...9 where !(cell / 2...cell * 3 / 2).contains(at[k] - at[k - 1]) { return evenly }
            return at
        }
        let xs = lines(horizontal: false), ys = lines(horizontal: true)
        return (xs, ys, found)
    }

    /// Measures each line near both of its ends, fits the four outer lines through those
    /// measurements (all ten lines count, so a faint or missing border doesn't matter) and
    /// returns where they meet, if that's more than a couple of pixels from the crop's corners.
    private func measureCorners(cell: Int) -> [CGPoint]? {
        /// Where a line crosses a band of columns (or rows) `a..<b`: the most inked spot near it.
        func cross(_ at: Int, horizontal: Bool, band a: Int, _ b: Int) -> Double? {
            let lo = max(3, at - cell / 4), hi = min(side - 4, at + cell / 4)
            guard lo < hi else { return nil }
            var best = lo, peak = -1.0
            for i in lo...hi {
                let d = coverage(i, horizontal: horizontal, from: a, to: b)
                if d > peak { peak = d; best = i }
            }
            return peak > 0.6 ? Double(best) : nil
        }
        /// A straight-line fit of the crossings against the line number, read at lines 0 and 9.
        func ends(_ lines: [Int], horizontal: Bool, band a: Int, _ b: Int) -> (Double, Double)? {
            let pts = lines.enumerated().compactMap { k, at in cross(at, horizontal: horizontal, band: a, b).map { (Double(k), $0) } }
            guard pts.count >= 5 else { return nil }
            let n = Double(pts.count)
            let mk = pts.map(\.0).reduce(0, +) / n, mv = pts.map(\.1).reduce(0, +) / n
            let sk = pts.map { ($0.0 - mk) * ($0.0 - mk) }.reduce(0, +)
            guard sk > 0 else { return nil }
            let slope = pts.map { ($0.0 - mk) * ($0.1 - mv) }.reduce(0, +) / sk
            return (mv - slope * mk, mv + slope * (9 - mk))
        }
        let near = (cell / 2, cell * 3), far = (side - cell * 3, side - cell / 2)
        let nearMid = Double(near.0 + near.1) / 2, farMid = Double(far.0 + far.1) / 2
        guard let left = ends(ys, horizontal: true, band: near.0, near.1),      // rows' heights near the left
              let right = ends(ys, horizontal: true, band: far.0, far.1),
              let top = ends(xs, horizontal: false, band: near.0, near.1),      // columns' x near the top
              let bottom = ends(xs, horizontal: false, band: far.0, far.1) else { return nil }
        /// Where the line through (x1, y1)-(x2, y2) meets the line through (x3, y3)-(x4, y4).
        func meet(_ p1: CGPoint, _ p2: CGPoint, _ p3: CGPoint, _ p4: CGPoint) -> CGPoint? {
            let d = (p1.x - p2.x) * (p3.y - p4.y) - (p1.y - p2.y) * (p3.x - p4.x)
            guard abs(d) > 1e-6 else { return nil }
            let a = p1.x * p2.y - p1.y * p2.x, b = p3.x * p4.y - p3.y * p4.x
            return CGPoint(x: (a * (p3.x - p4.x) - (p1.x - p2.x) * b) / d, y: (a * (p3.y - p4.y) - (p1.y - p2.y) * b) / d)
        }
        let topLine = (CGPoint(x: nearMid, y: left.0), CGPoint(x: farMid, y: right.0))
        let bottomLine = (CGPoint(x: nearMid, y: left.1), CGPoint(x: farMid, y: right.1))
        let leftLine = (CGPoint(x: top.0, y: nearMid), CGPoint(x: bottom.0, y: farMid))
        let rightLine = (CGPoint(x: top.1, y: nearMid), CGPoint(x: bottom.1, y: farMid))
        guard let tl = meet(topLine.0, topLine.1, leftLine.0, leftLine.1),
              let tr = meet(topLine.0, topLine.1, rightLine.0, rightLine.1),
              let br = meet(bottomLine.0, bottomLine.1, rightLine.0, rightLine.1),
              let bl = meet(bottomLine.0, bottomLine.1, leftLine.0, leftLine.1) else { return nil }
        let found = [tl, tr, br, bl]
        let s = CGFloat(side)
        let ideal = [CGPoint(x: 0, y: 0), CGPoint(x: s, y: 0), CGPoint(x: s, y: s), CGPoint(x: 0, y: s)]
        let off = zip(found, ideal).map { hypot($0.x - $1.x, $0.y - $1.y) }
        guard off.max()! > 2, off.max()! < s * 0.2 else { return nil }
        return found
    }

    /// Whitens a band around every grid line, as wide as the line plus a margin, and returns
    /// each band's half-width.
    private mutating func eraseLines() -> (x: [Int], y: [Int]) {
        func halfWidth(_ at: Int, vertical: Bool) -> Int {
            let peak = coverage(at, horizontal: !vertical)
            var w = 0
            while w < 12, at - w - 1 >= 0, at + w + 1 < side,
                  max(coverage(at - w - 1, horizontal: !vertical), coverage(at + w + 1, horizontal: !vertical)) > peak / 3 { w += 1 }
            return w + 4
        }
        let bx = xs.map { halfWidth($0, vertical: true) }, by = ys.map { halfWidth($0, vertical: false) }
        for i in 0..<side {
            for e in [0, 1, 2, side - 3, side - 2, side - 1] { px[e * side + i] = 255; px[i * side + e] = 255 }
        }
        for k in 0...9 {
            for y in max(0, ys[k] - by[k])...min(side - 1, ys[k] + by[k]) { for x in 0..<side { px[y * side + x] = 255 } }
            for x in max(0, xs[k] - bx[k])...min(side - 1, xs[k] + bx[k]) { for y in 0..<side { px[y * side + x] = 255 } }
        }
        return (bx, by)
    }

    // MARK: Cells

    /// The inside of a cell, between its lines' erased bands.
    func interior(_ cell: Int, bands: (x: [Int], y: [Int])) -> Box {
        let r = cell / 9, c = cell % 9
        return Box(x0: xs[c] + bands.x[c] + 1, y0: ys[r] + bands.y[r] + 1,
                   x1: max(xs[c] + bands.x[c] + 1, xs[c + 1] - bands.x[c + 1] - 1),
                   y1: max(ys[r] + bands.y[r] + 1, ys[r + 1] - bands.y[r + 1] - 1))
    }

    /// Sorts a cell's ink into blobs: one tall enough is a digit; only small ones are notes.
    private func classify(_ cell: Int, bands: (x: [Int], y: [Int])) -> Content {
        let box = interior(cell, bands: bands)
        let r = cell / 9, c = cell % 9
        let height = ys[r + 1] - ys[r], width = xs[c + 1] - xs[c]
        let blobs = self.blobs(in: box).filter { b in
            // Leftovers of a crooked line: thin, along the edge.
            let edge = b.x0 <= box.x0 + 1 || b.x1 >= box.x1 - 1 || b.y0 <= box.y0 + 1 || b.y1 >= box.y1 - 1
            // A frame around the cell (another app's selection): edge to edge, which no digit is.
            let across = (b.x0 <= box.x0 + 1 && b.x1 >= box.x1 - 1) || (b.y0 <= box.y0 + 1 && b.y1 >= box.y1 - 1)
            return !(edge && (b.width <= 4 || b.height <= 4)) && !across && b.width * b.height >= 6
        }
        guard let main = blobs.max(by: { $0.height < $1.height }) else { return .empty }
        // A short digit (old-style figures make a 1 or a 2 only x-height tall) still counts when it's
        // the cell's only mark and sits in the middle, where no note goes.
        let centered = abs((main.x0 + main.x1) / 2 - (xs[c] + xs[c + 1]) / 2) < width / 7
            && abs((main.y0 + main.y1) / 2 - (ys[r] + ys[r + 1]) / 2) < height / 7
        // Not two side by side, as another app's centered notes ("49") are.
        let alone = !blobs.contains { $0 != main && $0.height >= height / 10 }
        let tall = main.height >= height * 35 / 100 || (main.height >= height * 22 / 100 && centered && alone)
        if tall && main.height < height * 95 / 100 && main.width >= width / 25 {
            // Pieces of a broken stroke join the digit.
            let pieces = blobs.filter { $0.overlaps(main, margin: height / 12) }
            return .glyph(pieces.reduce(main) { $0.union($1) })
        }
        return blobs.contains { $0.height >= height / 10 } ? .notes : .empty
    }

    /// The bounding boxes of the dark blobs in `box` (8-connected). A blob starts at a dark pixel
    /// and grows through lighter ones too, so a stroke that thins out (a blurred 2's diagonal)
    /// doesn't split a digit in two.
    private func blobs(in box: Box) -> [Box] {
        let w = box.width, h = box.height
        guard w > 2, h > 2 else { return [] }
        var seen = [Bool](repeating: false, count: w * h)
        var found: [Box] = []
        var stack: [Int] = []
        func dark(_ x: Int, _ y: Int) -> Bool { px[(box.y0 + y) * side + box.x0 + x] < 150 }
        func inked(_ x: Int, _ y: Int) -> Bool { px[(box.y0 + y) * side + box.x0 + x] < 200 }
        for y0 in 0..<h {
            for x0 in 0..<w where !seen[y0 * w + x0] && dark(x0, y0) {
                var b = Box(x0: x0, y0: y0, x1: x0, y1: y0)
                seen[y0 * w + x0] = true
                stack.append(y0 * w + x0)
                while let i = stack.popLast() {
                    let x = i % w, y = i / w
                    b = b.union(Box(x0: x, y0: y, x1: x, y1: y))
                    for dy in -1...1 {
                        for dx in -1...1 {
                            let nx = x + dx, ny = y + dy
                            guard nx >= 0, ny >= 0, nx < w, ny < h, !seen[ny * w + nx], inked(nx, ny) else { continue }
                            seen[ny * w + nx] = true
                            stack.append(ny * w + nx)
                        }
                    }
                }
                found.append(Box(x0: b.x0 + box.x0, y0: b.y0 + box.y0, x1: b.x1 + box.x0, y1: b.y1 + box.y0))
            }
        }
        return found
    }

    /// For each digit, how much of its ink is colored: another app's own entries are often blue
    /// while its clues are black.
    private mutating func measureColor(_ rgba: [UInt8]) {
        for cell in 0..<81 {
            guard case .glyph(let b) = cells[cell] else { continue }
            var ink = 0, colored = 0
            for y in b.y0...b.y1 {
                // Every pixel of the digit that isn't paper: a blue's gray is lighter than black's.
                for x in b.x0...b.x1 where px[y * side + x] < 200 {
                    let i = (y * side + x) * 4
                    let r = Int(rgba[i]), g = Int(rgba[i + 1]), bl = Int(rgba[i + 2])
                    let hi = max(r, g, bl), lo = min(r, g, bl)
                    ink += 1
                    if hi - lo > 60 { colored += 1 }
                }
            }
            color[cell] = ink == 0 ? 0 : Double(colored) / Double(ink)
        }
    }

    // MARK: Helpers

    private func histogram(_ px: [UInt8]) -> [Int] {
        var h = [Int](repeating: 0, count: 256)
        for p in px { h[Int(p)] += 1 }
        return h
    }

    static func percentile(_ hist: [Int], _ p: Double) -> Int {
        let total = hist.reduce(0, +)
        var seen = 0
        for (v, n) in hist.enumerated() {
            seen += n
            if Double(seen) >= p * Double(total) { return v }
        }
        return 255
    }
}
