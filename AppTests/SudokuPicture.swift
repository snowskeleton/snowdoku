import CoreImage
import CoreImage.CIFilterBuiltins
import UIKit

/// Pictures of a sudoku for testing the grid reader: a clean screenshot, dark mode, another
/// app's notes and blue entries, and a crooked, blurry photo of a page.
enum SudokuPicture {
    struct Style {
        var dark = false
        /// Small digits in some empty cells, as another app draws notes.
        var notes: [Int: [Int]] = [:]
        /// Digits drawn in blue, as another app draws the player's entries.
        var entries: [Int: Int] = [:]
        var font = UIFont.systemFont(ofSize: 10)
    }

    /// The grid alone, `side` points square.
    static func grid(_ puzzle: String, side: CGFloat = 900, style: Style = Style()) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format).image { ctx in
            let paper = style.dark ? UIColor(white: 0.11, alpha: 1) : .white
            let ink = style.dark ? UIColor(white: 0.92, alpha: 1) : .black
            paper.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: side, height: side))
            let cell = side / 9
            func draw(_ text: String, at center: CGPoint, size: CGFloat, color: UIColor) {
                let attrs: [NSAttributedString.Key: Any] = [.font: style.font.withSize(size), .foregroundColor: color]
                let s = NSAttributedString(string: text, attributes: attrs)
                let b = s.size()
                s.draw(at: CGPoint(x: center.x - b.width / 2, y: center.y - b.height / 2))
            }
            for (i, ch) in puzzle.enumerated() {
                let r = i / 9, c = i % 9
                let center = CGPoint(x: (CGFloat(c) + 0.5) * cell, y: (CGFloat(r) + 0.5) * cell)
                if let v = ch.wholeNumberValue, v > 0 {
                    draw("\(v)", at: center, size: cell * 0.62, color: ink)
                } else if let v = style.entries[i] {
                    draw("\(v)", at: center, size: cell * 0.62, color: .systemBlue)
                } else if let ns = style.notes[i] {
                    for n in ns {
                        let nr = (n - 1) / 3, nc = (n - 1) % 3
                        let p = CGPoint(x: (CGFloat(c) + (CGFloat(nc) + 0.5) / 3) * cell, y: (CGFloat(r) + (CGFloat(nr) + 0.5) / 3) * cell)
                        draw("\(n)", at: p, size: cell * 0.24, color: .gray)
                    }
                }
            }
            let line = style.dark ? UIColor(white: 0.6, alpha: 1) : .black
            line.setStroke()
            for k in 0...9 {
                let path = UIBezierPath()
                path.lineWidth = k % 3 == 0 ? 5 : 1.5
                let x = min(max(CGFloat(k) * cell, path.lineWidth / 2), side - path.lineWidth / 2)
                path.move(to: CGPoint(x: x, y: 0)); path.addLine(to: CGPoint(x: x, y: side))
                path.move(to: CGPoint(x: 0, y: x)); path.addLine(to: CGPoint(x: side, y: x))
                path.stroke()
            }
        }
    }

    /// A phone screenshot: the grid with a title above and a number pad below.
    static func screenshot(_ puzzle: String, style: Style = Style()) -> UIImage {
        let size = CGSize(width: 1179, height: 2556)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            (style.dark ? UIColor.black : UIColor(white: 0.95, alpha: 1)).setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
            let text = style.dark ? UIColor.white : UIColor.black
            NSAttributedString(string: "Hard 3     04:12", attributes: [.font: UIFont.boldSystemFont(ofSize: 60), .foregroundColor: text])
                .draw(at: CGPoint(x: 60, y: 160))
            grid(puzzle, side: 1120, style: style).draw(at: CGPoint(x: 30, y: 420))
            for d in 1...9 {
                NSAttributedString(string: "\(d)", attributes: [.font: UIFont.systemFont(ofSize: 110), .foregroundColor: UIColor.systemBlue])
                    .draw(at: CGPoint(x: 70 + (d - 1) * 125, y: 1700))
            }
        }
    }

    /// A photo of the grid printed on a page: on a darker table, tilted in perspective, blurred.
    static func photo(_ puzzle: String) -> CIImage {
        let page = CGSize(width: 2400, height: 3000)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let printed = UIGraphicsImageRenderer(size: page, format: format).image { ctx in
            UIColor(red: 0.93, green: 0.91, blue: 0.85, alpha: 1).setFill()
            ctx.fill(CGRect(origin: .zero, size: page))
            let words = "the council voted on tuesday to extend the library hours and approved 3 new crossings"
            for y in stride(from: 80, to: 560, by: 60) {
                NSAttributedString(string: words, attributes: [.font: UIFont(name: "Times New Roman", size: 44) ?? .systemFont(ofSize: 44)])
                    .draw(at: CGPoint(x: 80, y: y))
            }
            var style = Style()
            style.font = UIFont(name: "Times New Roman", size: 10) ?? .systemFont(ofSize: 10)
            grid(puzzle, side: 1700, style: style).draw(at: CGPoint(x: 350, y: 650))
        }
        let flat = CIImage(cgImage: printed.cgImage!)
        let tilt = CIFilter.perspectiveTransform()
        tilt.inputImage = flat
        tilt.topLeft = CGPoint(x: 260, y: 2950); tilt.topRight = CGPoint(x: 2250, y: 2850)
        tilt.bottomRight = CGPoint(x: 2400, y: 0); tilt.bottomLeft = CGPoint(x: 0, y: 120)
        let table = CIImage(color: CIColor(red: 0.35, green: 0.27, blue: 0.2)).cropped(to: CGRect(x: -200, y: -200, width: 2800, height: 3400))
        let blurred = tilt.outputImage!.composited(over: table).applyingGaussianBlur(sigma: 2)
        return blurred.cropped(to: CGRect(x: -200, y: -200, width: 2800, height: 3400))
    }
}
