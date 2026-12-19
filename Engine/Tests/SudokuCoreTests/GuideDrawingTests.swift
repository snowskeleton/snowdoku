import Foundation
import Testing
@testable import SudokuCore

/// Hints and tutorials draw steps the way guided mode does (`GuideDrawing`). Over the bundled
/// drills, a drawing must explain its whole move: every other spot of a single crossed off, every
/// note a shape takes out reached by an arrow.
@Suite struct GuideDrawingTests {
    static let drills: [Drill] = {
        let url = URL(filePath: #filePath).deletingLastPathComponent()
            .appending(path: "../../../App/Resources/Drills.json").standardized
        return (try? JSONDecoder().decode([Drill].self, from: Data(contentsOf: url))) ?? []
    }()

    func drawing(_ d: Drill) -> (Step, GuideDrawing?)? {
        guard let s = d.step() else { return nil }
        let notes = d.showsNotes ? d.candidates : Array(repeating: 0, count: 81)
        return (s, GuideDrawing(s, values: d.values.cells, notes: notes, ruledOut: Array(repeating: 0, count: 81)))
    }

    @Test func singlesCrossOffEveryOtherSpot() throws {
        let singles: Set<Technique> = [.hiddenSingleBox, .hiddenSingleLine, .pairSingleBox, .pairSingleLine]
        let drills = Self.drills.filter { singles.contains($0.technique) }
        #expect(drills.count > 40)
        var gaps: [String] = []
        for d in drills {
            guard let (s, g) = drawing(d), let pl = s.placements.first, let h = s.houses.first else { continue }
            let others = Set(Geometry.houses[h].filter { $0 != pl.cell && d.values[$0] == 0 })
            let crossed = Set(g?.rays.flatMap(\.crossed) ?? [])
            if !others.subtracting(crossed).isEmpty { gaps.append("\(s.technique.rawValue): \(d.values.string)") }
        }
        #expect(gaps.isEmpty, "\(gaps.count) singles leave spots unexplained: \(gaps.prefix(3))")
    }

    @Test func shapesReachEveryRemovedNote() throws {
        let shaped: Set<Technique> = [.pointing, .claiming, .nakedPair, .xWing, .swordfish, .skyscraper, .twoStringKite,
                                      .xyWing, .xyzWing, .wWing]
        let drills = Self.drills.filter { shaped.contains($0.technique) }
        #expect(drills.count > 100)
        var drawn = 0
        for d in drills {
            guard let (s, g) = drawing(d), let shape = g?.shape else { continue }
            drawn += 1
            let reached = Set(shape.arrows.flatMap(\.reaches))
            for e in s.eliminations { #expect(reached.contains(e.cell), "\(s.technique.rawValue): \(e) has no arrow") }
            // The pattern stage hides the arrows, which point at the answer.
            #expect(shape.withoutArrows.arrows.isEmpty)
        }
        // Most of these techniques' steps have a shape.
        #expect(drawn * 10 > drills.count * 8, "only \(drawn) of \(drills.count) drawn")
    }

    @Test func placementsOtherThanSinglesHaveNoDrawing() throws {
        for d in Self.drills where d.technique == .nakedSingle || d.technique == .fullHouse {
            #expect(drawing(d)?.1 == nil)
        }
    }
}
