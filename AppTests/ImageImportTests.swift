import CoreImage
import Foundation
import Testing
import UIKit
import SudokuCore
@testable import Snowdoku

/// Puzzle import from pictures: Vision reading synthetic and real screenshots on the simulator.
/// Slow on CI's small runner, so CI skips this suite (`-skip-testing:SnowdokuTests/ImageImportTests`).
/// Run it locally after touching `App/Import/` or these pictures.
@MainActor @Suite struct ImageImportTests {

    @Test func readsAScreenshotOfJustTheGrid() async {
        let r = await GridReader.read(CIImage(image: SudokuPicture.grid(ImportTests.puzzle))!)
        #expect(ImportTests.differences(r) == [])
        #expect(r.unsure.isEmpty)
        #expect(r.image != nil)
    }

    @Test func readsAPhoneScreenshotAroundTheGrid() async {
        // The number pad below the grid must not be read as clues.
        let r = await GridReader.read(CIImage(image: SudokuPicture.screenshot(ImportTests.puzzle))!)
        #expect(ImportTests.differences(r) == [])
    }

    @Test func readsDarkMode() async {
        var style = SudokuPicture.Style()
        style.dark = true
        let r = await GridReader.read(CIImage(image: SudokuPicture.screenshot(ImportTests.puzzle, style: style))!)
        #expect(ImportTests.differences(r) == [])
    }

    @Test func leavesOutNotesAndColoredEntries() async {
        var style = SudokuPicture.Style()
        style.notes = [ImportTests.cell(1, 3): [1, 2, 4], ImportTests.cell(1, 4): [2, 6], ImportTests.cell(3, 1): [1, 2], ImportTests.cell(9, 1): [1, 2, 3]]
        style.entries = [ImportTests.cell(1, 6): 8, ImportTests.cell(1, 7): 9]
        let r = await GridReader.read(CIImage(image: SudokuPicture.grid(ImportTests.puzzle, style: style))!)
        #expect(ImportTests.differences(r) == [])
        #expect(r.leftOut == [ImportTests.cell(1, 6): 8, ImportTests.cell(1, 7): 9])
    }

    @Test func readsATiltedBlurryPhoto() async {
        let r = await GridReader.read(SudokuPicture.photo(ImportTests.puzzle))
        #expect(ImportTests.differences(r) == [])
    }

    /// Real screenshots of Snowdoku itself (`Fixtures/`), as a player would paste them.
    static func fixture(_ name: String) throws -> CIImage {
        let bundle = try #require(Bundle.allBundles.first { $0.bundleURL.pathExtension == "xctest" })
        let url = try #require(bundle.url(forResource: name, withExtension: "png"))
        return try #require(CIImage(contentsOf: url))
    }

    @Test func readsAScreenshotFullOfNotes() async throws {
        // Centered and gridded notes, a selected cell with its tint and outline, faint hairlines.
        let r = await GridReader.read(try Self.fixture("screenshot-notes"))
        let givens = "..7....13" + "6....19.." + "..526..7." + "....54.3." + "2........" + "...38...6" + ".7......2" + "8..4....." + "..4..5..9"
        #expect(ImportTests.differences(r, Grid(givens)!.cells) == [])
        #expect(r.leftOut.isEmpty)
    }

    @Test func readsADarkScreenshotWithEntries() async throws {
        // The player's blue entries are left out, and every one of them is right.
        let r = await GridReader.read(try Self.fixture("screenshot-dark-entries"))
        #expect(ImportTests.differences(r) == [])
        let solution = try #require(BruteForce.solution(Grid(ImportTests.puzzle)!))
        #expect(r.leftOut.count == 21)
        #expect(r.leftOut.allSatisfy { solution[$0.key] == Int($0.value) })
    }

    @Test func aPictureWithoutAGridReadsNothing() async {
        let blank = UIGraphicsImageRenderer(size: CGSize(width: 400, height: 300)).image { ctx in
            UIColor.white.setFill(); ctx.fill(CGRect(x: 0, y: 0, width: 400, height: 300))
        }
        let r = await GridReader.read(CIImage(image: blank)!)
        #expect(r.count == 0)
    }

    @Test func putsBackLeftOutDigits() async {
        var style = SudokuPicture.Style()
        style.entries = [ImportTests.cell(1, 6): 8]
        let draft = ImportDraft()
        await draft.read(CIImage(image: SudokuPicture.grid(ImportTests.puzzle, style: style))!)
        #expect(draft.leftOut == [ImportTests.cell(1, 6): 8])
        #expect(draft.digits[ImportTests.cell(1, 6)] == 0)
        draft.restoreLeftOut()
        #expect(draft.digits[ImportTests.cell(1, 6)] == 8)
        #expect(draft.leftOut.isEmpty)
    }
}
