import CoreGraphics
import CoreImage
import CoreImage.CIFilterBuiltins
import Foundation
import Vision

/// Reads a sudoku from a photo or a screenshot, on the device. It looks for the grid's outline
/// and straightens the grid (`GridScan` then finds its lines and sorts each cell's ink into a
/// digit, notes or nothing), then lays the digits out as evenly spaced lines of text for Vision's
/// text recognizer, which reads a line of digits far better than digits scattered over a grid.
enum GridReader {
    /// The straightened grid's side, in pixels (100 per cell).
    static let side = 900

    private static let context = CIContext(options: [.cacheIntermediates: false])

    /// Reads `image`, which should already be upright. Never fails: whatever it can't read comes
    /// back empty, for the player to fill in.
    static func read(_ image: CIImage) async -> GridReading {
        // With barely any grid lines it isn't a sudoku, whatever digits it has.
        guard let scan = await bestScan(image), scan.scan.gridness >= 10 else { return GridReading() }
        return await read(scan.scan, image: scan.image)
    }

    /// The likeliest grid in the image: of the places a grid could be, the one whose straightened
    /// crop has the most grid lines where a sudoku's should be, then the most digits.
    static func bestScan(_ image: CIImage) async -> (scan: GridScan, image: CGImage)? {
        let image = prepared(image)
        guard image.extent.width >= 50, image.extent.height >= 50 else { return nil }
        let outlines = await gridOutlines(image)
        var best = best(in: image, among: candidates(image, outlines: outlines))
        // A grid at an angle inside a bigger outline (a photographed page): flatten the outline
        // and look again inside it, where the grid now runs straight.
        if (best?.scan.gridness ?? 0) < 16 {
            for q in outlines.prefix(3) {
                guard let flat = flattened(image, q) else { continue }
                let inner = candidates(flat, outlines: await gridOutlines(flat))
                if let b = Self.best(in: flat, among: inner), b.rank > best?.rank ?? -1 { best = b }
            }
        }
        return best.map { ($0.scan, $0.image) }
    }

    private struct Found {
        var scan: GridScan
        var image: CGImage
        var rank: Int
    }

    /// Where a grid could be: Vision's outlines, the hull of them all (Vision sometimes finds
    /// only the 3 × 3 boxes, which together span the grid), grids found from their lines, and the
    /// whole image when it's about square (a tight crop, or a screenshot of just the grid).
    private static func candidates(_ image: CIImage, outlines: [Quad]) -> [Quad] {
        let e = image.extent
        var all = Array(outlines.prefix(5))
        if all.count >= 2 { all.append(Quad(hull: all)) }
        all += straightGrids(image)
        if all.isEmpty || min(e.width, e.height) / max(e.width, e.height) > 0.8 { all.append(Quad(e)) }
        return all
    }

    private static func best(in image: CIImage, among candidates: [Quad]) -> Found? {
        let tolerance = hypot(image.extent.width, image.extent.height) * 0.01
        var tried: [Quad] = []
        var best: Found?
        for q in candidates where !tried.contains(where: { $0.isClose(to: q, tolerance: tolerance) }) {
            tried.append(q)
            guard var (color, scan) = straightened(image, q) else { continue }
            // A crop that's a little crooked (a corner of the outline misplaced, a page not quite
            // flat) gets straightened again, through where its lines say the corners are.
            if let c = scan.corners {
                let s = CGFloat(side)
                let refined = Quad(q, mapping: c.map { CGPoint(x: $0.x / s, y: $0.y / s) })
                if let (color2, scan2) = straightened(image, refined), scan2.gridness >= scan.gridness { (color, scan) = (color2, scan2) }
            }
            let digits = scan.cells.filter { if case .glyph = $0 { true } else { false } }.count
            let rank = scan.gridness * 100 + digits
            if rank > best?.rank ?? -1 { best = Found(scan: scan, image: color, rank: rank) }
        }
        return best
    }

    /// The quad's contents with the perspective taken out, at about their size in the image.
    private static func flattened(_ image: CIImage, _ q: Quad) -> CIImage? {
        let f = CIFilter.perspectiveCorrection()
        f.inputImage = image
        f.topLeft = q.topLeft; f.topRight = q.topRight
        f.bottomRight = q.bottomRight; f.bottomLeft = q.bottomLeft
        guard let out = f.outputImage, !out.extent.isInfinite, out.extent.width > 50, out.extent.height > 50 else { return nil }
        return prepared(out)
    }

    /// Grids drawn straight on, found from their lines (`GridLocator`).
    static func straightGrids(_ image: CIImage) -> [Quad] {
        let e = image.extent
        let s = min(1, 1200 / max(e.width, e.height))
        let w = Int(e.width * s), h = Int(e.height * s)
        guard w > 20, h > 20, let cg = context.createCGImage(image, from: e),
              let gray = pixels(cg, width: w, height: h, gray: true) else { return [] }
        return GridLocator(gray: gray, width: w, height: h).grids().prefix(3).map { r in
            // Back to image coordinates, origin at the bottom left.
            Quad(CGRect(x: r.minX / s, y: e.height - r.maxY / s, width: r.width / s, height: r.height / s))
        }
    }

    // MARK: Finding the grid

    /// The four corners of a possible grid, in image coordinates (origin at the bottom left).
    struct Quad {
        var topLeft, topRight, bottomRight, bottomLeft: CGPoint

        init(_ r: CGRect) {
            topLeft = CGPoint(x: r.minX, y: r.maxY); topRight = CGPoint(x: r.maxX, y: r.maxY)
            bottomRight = CGPoint(x: r.maxX, y: r.minY); bottomLeft = CGPoint(x: r.minX, y: r.minY)
        }

        init(_ o: RectangleObservation, in size: CGSize) {
            func p(_ n: NormalizedPoint) -> CGPoint { CGPoint(x: n.x * size.width, y: n.y * size.height) }
            topLeft = p(o.topLeft); topRight = p(o.topRight); bottomRight = p(o.bottomRight); bottomLeft = p(o.bottomLeft)
        }

        /// The outermost corners of several quads.
        init(hull quads: [Quad]) {
            let all = quads.flatMap(\.corners)
            func extreme(_ f: (CGPoint) -> CGFloat) -> CGPoint { all.max { f($0) < f($1) } ?? .zero }
            topLeft = extreme { $0.y - $0.x }; topRight = extreme { $0.x + $0.y }
            bottomRight = extreme { $0.x - $0.y }; bottomLeft = extreme { -$0.x - $0.y }
        }

        /// The quad inside `q` whose corners sit at `points` (top left, top right, bottom right,
        /// bottom left) of `q` straightened to a unit square, origin at its top left.
        init(_ q: Quad, mapping points: [CGPoint]) {
            topLeft = q.point(points[0]); topRight = q.point(points[1])
            bottomRight = q.point(points[2]); bottomLeft = q.point(points[3])
        }

        var corners: [CGPoint] { [topLeft, topRight, bottomRight, bottomLeft] }

        /// The point of the quad at `p` of the unit square it straightens to (x from left to right,
        /// y from top to bottom): the perspective mapping (Heckbert's square-to-quad).
        func point(_ p: CGPoint) -> CGPoint {
            let (p0, p1, p2, p3) = (topLeft, topRight, bottomRight, bottomLeft)
            let sx = p0.x - p1.x + p2.x - p3.x, sy = p0.y - p1.y + p2.y - p3.y
            var g: CGFloat = 0, h: CGFloat = 0
            if abs(sx) > 1e-9 || abs(sy) > 1e-9 {
                let dx1 = p1.x - p2.x, dx2 = p3.x - p2.x, dy1 = p1.y - p2.y, dy2 = p3.y - p2.y
                let den = dx1 * dy2 - dx2 * dy1
                guard abs(den) > 1e-9 else { return p0 }
                g = (sx * dy2 - dx2 * sy) / den
                h = (dx1 * sy - sx * dy1) / den
            }
            let a = p1.x - p0.x + g * p1.x, b = p3.x - p0.x + h * p3.x
            let d = p1.y - p0.y + g * p1.y, e = p3.y - p0.y + h * p3.y
            let w = g * p.x + h * p.y + 1
            return CGPoint(x: (a * p.x + b * p.y + p0.x) / w, y: (d * p.x + e * p.y + p0.y) / w)
        }

        var area: CGFloat {
            let c = corners
            var s: CGFloat = 0
            for i in 0..<4 { let a = c[i], b = c[(i + 1) % 4]; s += a.x * b.y - b.x * a.y }
            return abs(s) / 2
        }

        /// Whether every corner is within `tolerance` of the other's.
        func isClose(to o: Quad, tolerance: CGFloat) -> Bool {
            zip(corners, o.corners).allSatisfy { hypot($0.x - $1.x, $0.y - $1.y) < tolerance }
        }
    }

    /// Moves the image to the origin and scales big photos down: 2000 pixels is plenty to read
    /// a grid that fills a fair part of the frame.
    static func prepared(_ image: CIImage) -> CIImage {
        guard !image.extent.isInfinite else { return image.cropped(to: .zero) }
        var img = image.transformed(by: CGAffineTransform(translationX: -image.extent.minX, y: -image.extent.minY))
        let longest = max(img.extent.width, img.extent.height)
        if longest > 2000 {
            img = img.applyingFilter("CILanczosScaleTransform", parameters: [kCIInputScaleKey: 2000 / longest, kCIInputAspectRatioKey: 1])
        }
        return img
    }

    /// Square-ish outlines that could be the grid, biggest first.
    static func gridOutlines(_ image: CIImage) async -> [Quad] {
        var request = DetectRectanglesRequest()
        request.minimumAspectRatio = 0.5
        request.maximumAspectRatio = 1
        request.quadratureToleranceDegrees = 30
        request.minimumSize = 0.2
        request.minimumConfidence = 0.3
        request.maximumObservations = 8
        guard let found = try? await request.perform(on: image) else { return [] }
        let size = image.extent.size
        let tolerance = hypot(size.width, size.height) * 0.02
        var kept: [Quad] = []
        for q in found.map({ Quad($0, in: size) }).sorted(by: { $0.area > $1.area })
        where !kept.contains(where: { $0.isClose(to: q, tolerance: tolerance) }) {
            kept.append(q)
        }
        return kept
    }

    /// The quad's contents, straightened to `side` × `side`: as photographed, and scanned.
    static func straightened(_ image: CIImage, _ q: Quad) -> (CGImage, GridScan)? {
        let f = CIFilter.perspectiveCorrection()
        f.inputImage = image
        f.topLeft = q.topLeft; f.topRight = q.topRight
        f.bottomRight = q.bottomRight; f.bottomLeft = q.bottomLeft
        guard var out = f.outputImage, !out.extent.isInfinite, out.extent.width > 9, out.extent.height > 9 else { return nil }
        out = out.transformed(by: CGAffineTransform(translationX: -out.extent.minX, y: -out.extent.minY))
        out = out.transformed(by: CGAffineTransform(scaleX: CGFloat(side) / out.extent.width, y: CGFloat(side) / out.extent.height))
        guard let color = context.createCGImage(out, from: CGRect(x: 0, y: 0, width: side, height: side)),
              let gray = pixels(color, width: side, height: side, gray: true),
              let rgba = pixels(color, width: side, height: side, gray: false) else { return nil }
        return (color, GridScan(gray: gray, rgba: rgba, side: side))
    }

    /// The image's pixels, scaled to `width` × `height`, top row first: 8-bit gray, or RGBA.
    /// Transparency counts as white.
    static func pixels(_ image: CGImage, width: Int, height: Int, gray: Bool) -> [UInt8]? {
        let channels = gray ? 1 : 4
        var px = [UInt8](repeating: 255, count: width * height * channels)
        let ok = px.withUnsafeMutableBytes { buf -> Bool in
            let space = gray ? CGColorSpaceCreateDeviceGray() : CGColorSpaceCreateDeviceRGB()
            let info = gray ? CGImageAlphaInfo.none.rawValue : CGImageAlphaInfo.noneSkipLast.rawValue
            guard let ctx = CGContext(data: buf.baseAddress, width: width, height: height, bitsPerComponent: 8,
                                      bytesPerRow: width * channels, space: space, bitmapInfo: info) else { return false }
            ctx.interpolationQuality = .high
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        return ok ? px : nil
    }

    /// A gray image from pixels, top row first.
    static func grayImage(_ px: [UInt8], width: Int, height: Int) -> CGImage? {
        guard let provider = CGDataProvider(data: Data(px) as CFData) else { return nil }
        return CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 8, bytesPerRow: width,
                       space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.none.rawValue),
                       provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }

    // MARK: Reading the digits

    /// The digits laid out for the recognizer: each in a slot of the same size, in lines of up to
    /// nine, with gaps between them.
    struct Montage {
        static let glyph = 64, gap = 32, margin = 48, perLine = 9
        static var pitch: Int { glyph + gap }
        static var linePitch: Int { glyph * 2 }

        /// The cell in each slot, in reading order.
        let cells: [Int]
        let width: Int, height: Int
        var px: [UInt8]

        /// `repeats` copies of each glyph side by side make a slot a "word", which a lone digit
        /// sometimes needs before the recognizer will read it.
        init(_ scan: GridScan, cells: [Int], repeats: Int = 1) {
            self.cells = cells
            let lines = (cells.count + Self.perLine - 1) / Self.perLine
            let slotsPerLine = min(cells.count, Self.perLine) * repeats
            width = 2 * Self.margin + slotsPerLine * Self.pitch - Self.gap
            height = 2 * Self.margin + lines * Self.linePitch - Self.glyph
            px = [UInt8](repeating: 255, count: width * height)
            for (i, cell) in cells.enumerated() {
                guard case .glyph(let b) = scan.cells[cell] else { continue }
                for k in 0..<repeats {
                    draw(scan, b, slot: (i % Self.perLine) * repeats + k, line: i / Self.perLine)
                }
            }
        }

        /// Copies a glyph into a slot, scaled to the slot's height (or width, for a wide one) and centered.
        private mutating func draw(_ scan: GridScan, _ b: GridScan.Box, slot: Int, line: Int) {
            let s = Double(Self.glyph) / Double(max(b.width, b.height))
            let w = Int(Double(b.width) * s), h = Int(Double(b.height) * s)
            let ox = Self.margin + slot * Self.pitch + (Self.glyph - w) / 2
            let oy = Self.margin + line * Self.linePitch + (Self.glyph - h) / 2
            for y in 0..<h {
                for x in 0..<w {
                    // Bilinear sample of the scan.
                    let fx = Double(b.x0) + (Double(x) + 0.5) / s - 0.5, fy = Double(b.y0) + (Double(y) + 0.5) / s - 0.5
                    let x0 = min(max(Int(fx), 0), scan.side - 2), y0 = min(max(Int(fy), 0), scan.side - 2)
                    let tx = min(max(fx - Double(x0), 0), 1), ty = min(max(fy - Double(y0), 0), 1)
                    func p(_ x: Int, _ y: Int) -> Double { Double(scan.px[y * scan.side + x]) }
                    let v = (p(x0, y0) * (1 - tx) + p(x0 + 1, y0) * tx) * (1 - ty) + (p(x0, y0 + 1) * (1 - tx) + p(x0 + 1, y0 + 1) * tx) * ty
                    px[(oy + y) * width + ox + x] = UInt8(v)
                }
            }
        }

        /// The slot (line, index) whose glyph's center is nearest a point, in pixels from the top left.
        func slot(x: Double, y: Double) -> (line: Int, index: Int) {
            (Int(((y - Double(Self.margin) - Double(Self.glyph) / 2) / Double(Self.linePitch)).rounded()),
             Int(((x - Double(Self.margin) - Double(Self.glyph) / 2) / Double(Self.pitch)).rounded()))
        }
    }

    /// One reading of a slot.
    struct Read {
        var digit: UInt8
        var confidence: Float
    }

    /// Reads a montage: what each slot says, by slot number (`repeats` slots per cell).
    static func read(_ m: Montage, repeats: Int = 1) async -> [Int: [Read]] {
        guard let image = grayImage(m.px, width: m.width, height: m.height) else { return [:] }
        var request = RecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = false
        request.recognitionLanguages = [Locale.Language(identifier: "en-US")]
        request.minimumTextHeightFraction = 0
        guard let found = try? await request.perform(on: image) else { return [:] }
        var reads: [Int: [Read]] = [:]
        let w = Double(m.width), h = Double(m.height)
        for o in found {
            guard let text = o.topCandidates(1).first else { continue }
            let s = text.string
            let chars = s.indices.filter { !s[$0].isWhitespace }
            // The slots the whole line of text spans (its first glyph's center half a glyph in from
            // its left edge, give or take the box's padding); a digit apiece when the counts agree.
            let ob = o.boundingBox.cgRect
            let first = m.slot(x: ob.minX * w + Double(Montage.glyph) / 2, y: (1 - ob.midY) * h)
            let last = m.slot(x: ob.maxX * w - Double(Montage.glyph) / 2, y: (1 - ob.midY) * h)
            let spanned = first.line == last.line ? last.index - first.index + 1 : -1
            for (n, i) in chars.enumerated() {
                let slot: (line: Int, index: Int)
                if spanned == chars.count {
                    slot = (first.line, first.index + n)
                } else if let b = text.boundingBox(for: i..<s.index(after: i))?.boundingBox.cgRect, b.width * w < Double(Montage.pitch) * 1.2 {
                    slot = m.slot(x: b.midX * w, y: (1 - b.midY) * h)
                } else {
                    continue
                }
                guard slot.index >= 0, slot.index < Montage.perLine * repeats, let d = digit(s[i]) else { continue }
                let key = slot.line * Montage.perLine + slot.index / repeats
                reads[key, default: []].append(Read(digit: d, confidence: text.confidence))
            }
        }
        return reads
    }

    /// A digit, allowing for the letters the recognizer mistakes digits for.
    static func digit(_ ch: Character) -> UInt8? {
        if let v = ch.wholeNumberValue, (1...9).contains(v) { return UInt8(v) }
        switch ch {
        case "l", "I", "|", "i", "!", "]", "[": return 1
        case "Z", "z": return 2
        case "S", "s", "$": return 5
        case "b", "G": return 6
        case "B": return 8
        case "g", "q": return 9
        default: return nil
        }
    }

    /// Reads the digits of a scanned grid.
    static func read(_ scan: GridScan, image: CGImage) async -> GridReading {
        var reading = GridReading()
        reading.image = image
        let glyphs = (0..<81).filter { if case .glyph = scan.cells[$0] { true } else { false } }
        guard !glyphs.isEmpty else { return reading }
        var result: [Int: Read] = [:]
        // First as lines of digits; then whatever didn't read, each digit as a word of three.
        let first = await read(Montage(scan, cells: glyphs))
        for (slot, reads) in first where slot < glyphs.count {
            if let r = reads.max(by: { $0.confidence < $1.confidence }), reads.count == 1 || Set(reads.map(\.digit)).count == 1 {
                result[glyphs[slot]] = r
            }
        }
        let missed = glyphs.filter { result[$0] == nil }
        if !missed.isEmpty {
            let second = await read(Montage(scan, cells: missed, repeats: 3), repeats: 3)
            for (slot, reads) in second where slot < missed.count {
                // Two of the three copies must agree.
                let counts = Dictionary(grouping: reads, by: \.digit)
                if let (d, rs) = counts.max(by: { $0.value.count < $1.value.count }), rs.count >= 2 {
                    result[missed[slot]] = Read(digit: d, confidence: rs.map(\.confidence).max() ?? 0)
                }
            }
        }
        for cell in glyphs {
            guard let r = result[cell] else { reading.unsure.insert(cell); continue }
            reading.digits[cell] = r.digit
            if r.confidence < 0.3 { reading.unsure.insert(cell) }
        }
        // Another app's own entries are often colored where its clues are black: leave them out.
        let neutral = glyphs.filter { reading.digits[$0] != 0 && scan.color[$0] < 0.2 }
        let colored = glyphs.filter { reading.digits[$0] != 0 && scan.color[$0] > 0.5 }
        if neutral.count >= 10 && !colored.isEmpty && colored.count < neutral.count {
            for cell in colored {
                reading.leftOut[cell] = reading.digits[cell]
                reading.digits[cell] = 0
                reading.unsure.remove(cell)
            }
        }
        return reading
    }
}
