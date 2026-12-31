import CoreGraphics
import CoreImage
import Foundation
import Observation
import SudokuCore

/// The import screen's grid: what was read from an image or text, the player's corrections, and
/// whether it can be played.
@Observable @MainActor
final class ImportDraft {
    /// Each cell's digit, row by row; 0 for a blank.
    private(set) var digits = [UInt8](repeating: 0, count: 81)
    /// Cells the reader wasn't sure of. Editing a cell takes it off.
    private(set) var unsure = Set<Int>()
    /// Colored digits the reader left out as another app's entries (`GridReading.leftOut`).
    private(set) var leftOut: [Int: UInt8] = [:]
    /// The grid as straightened from the image, to compare with.
    private(set) var photo: CGImage?
    var selected: Int?
    /// True once there's a grid to review: read from an image or text, or started blank.
    private(set) var started = false
    private(set) var reading = false
    /// A note about the last thing brought in ("No grid found…"), cleared by the next.
    private(set) var message: String?
    private(set) var status = ImportStatus.empty
    /// Where the grid came from (camera, photos, file, paste, drop, typed), for metrics.
    var source = "typed"
    /// The digits as read, before the player's corrections, for metrics.
    private var asRead: [UInt8]?
    private var checking: Task<Void, Never>?

    // MARK: Bringing a puzzle in

    func read(imageData data: Data) async {
        guard let image = CIImage(data: data, options: [.applyOrientationProperty: true]) else {
            message = "That image couldn't be opened."
            Metrics.importRead(source: source, found: false, clues: 0, unsure: 0)
            return
        }
        await read(image)
    }

    /// Reads a photo or screenshot, already upright.
    func read(_ image: CIImage) async {
        reading = true
        defer { reading = false }
        let r = await Task.detached(priority: .userInitiated) { await GridReader.read(image) }.value
        take(r)
    }

    /// Puts what was read in the grid. A picture with no puzzle in it leaves the one under review alone.
    func take(_ r: GridReading) {
        message = r.image == nil ? "No sudoku found. Try a closer photo, or type the puzzle in."
            : r.count == 0 ? "No digits found. Try a sharper photo, or type the puzzle in." : nil
        Metrics.importRead(source: source, found: r.image != nil, clues: r.count, unsure: r.unsure.count)
        if r.count == 0 && digits.contains(where: { $0 != 0 }) { return }
        photo = r.image
        unsure = r.unsure
        leftOut = r.leftOut
        selected = nil
        set(r.digits)
        started = true
        asRead = r.digits
    }

    /// Reads 81 digits from text, with 0, `.` or `_` for blanks; returns false if it isn't one.
    @discardableResult
    func read(text: String) -> Bool {
        guard let grid = Self.grid(fromText: text) else {
            message = "That isn't a sudoku. Paste 81 digits, with 0 or . for blanks."
            return false
        }
        photo = nil; unsure = []; leftOut = [:]; selected = nil; message = nil
        set(grid)
        started = true
        asRead = grid
        Metrics.importRead(source: source, found: true, clues: grid.filter { $0 != 0 }.count, unsure: 0)
        return true
    }

    func read(_ payload: ImportPayload) async {
        switch payload.content {
        case .image(let data): await read(imageData: data)
        case .text(let text): read(text: text)
        }
    }

    /// An empty grid to type a puzzle into.
    func startBlank() {
        source = "typed"; asRead = nil
        photo = nil; unsure = []; leftOut = [:]; message = nil
        set([UInt8](repeating: 0, count: 81))
        selected = 0
        started = true
    }

    /// Back to choosing where the puzzle comes from.
    func reset() {
        checking?.cancel()
        photo = nil; unsure = []; leftOut = [:]; message = nil; selected = nil
        digits = [UInt8](repeating: 0, count: 81)
        status = .empty
        started = false
    }

    /// The grid in a piece of text: 81 cells of digits and blanks (0, `.`, `_`), ignoring line
    /// breaks, spaces, and the borders some apps draw with `|`, `-` and `+`. Failing that, the text's
    /// digits and dots alone, if there are exactly 81 of them.
    nonisolated static func grid(fromText text: String) -> [UInt8]? {
        if let g = Grid(text.trimmingCharacters(in: .whitespacesAndNewlines)) { return g.cells }
        let cells = text.compactMap { ch -> UInt8? in
            if let v = ch.wholeNumberValue, (0...9).contains(v), ch.isASCII { return UInt8(v) }
            return ch == "." ? 0 : nil
        }
        return cells.count == 81 ? cells : nil
    }

    // MARK: Editing

    /// Selects a cell, or deselects it if it's already selected.
    func tap(_ cell: Int) {
        selected = selected == cell ? nil : cell
    }

    /// Puts a digit (0 to clear) in the selected cell. From the pad, entering the digit a cell
    /// already holds clears it, as on the board; typing doesn't.
    func enter(_ digit: UInt8, toggles: Bool = true) {
        guard let c = selected else { return }
        unsure.remove(c)
        leftOut[c] = nil
        message = nil
        var d = digits
        d[c] = toggles && digits[c] == digit ? 0 : digit
        set(d)
    }

    func erase() { enter(0) }

    /// Reports the puzzle going to the board: its source, clues, and how many cells were corrected.
    func reportPlayed() {
        let corrected = asRead.map { read in (0..<81).filter { read[$0] != digits[$0] }.count } ?? 0
        Metrics.importPlayed(source: source, clues: digits.filter { $0 != 0 }.count, corrected: corrected)
    }

    /// Moves the selection, wrapping at the edges (to the next row, like reading).
    func move(by step: Int) {
        selected = ((selected ?? -step) + step + 81) % 81
    }

    /// Puts back the colored digits the reader left out.
    func restoreLeftOut() {
        var d = digits
        for (c, v) in leftOut where d[c] == 0 { d[c] = v }
        leftOut = [:]
        set(d)
    }

    // MARK: Checking

    private func set(_ new: [UInt8]) {
        digits = new
        checking?.cancel()
        // Clashes and too few clues show at once; only a plausible grid needs the solver.
        if let quick = ImportStatus.quickCheck(new) { status = quick; return }
        status = .checking
        checking = Task {
            let result = await Task.detached(priority: .userInitiated) { ImportStatus.check(new) }.value
            if !Task.isCancelled { status = result }
        }
    }
}
