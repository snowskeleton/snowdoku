import Foundation
import Testing
@testable import SudokuCore

@Suite struct PatternDigitTests {
    static let drills: [Drill] = {
        let url = URL(filePath: #filePath).deletingLastPathComponent()
            .appending(path: "../../../App/Resources/Drills.json").standardized
        return (try? JSONDecoder().decode([Drill].self, from: Data(contentsOf: url))) ?? []
    }()

    /// Every drill's move has a digit to pick out, and a one-digit pattern picks its own digit.
    @Test func everyStepHasOne() {
        #expect(Self.drills.count > 500)
        for d in Self.drills {
            guard let s = d.step() else { continue }
            let digit = s.patternDigit(in: d.board)
            #expect(digit.map { (1...9).contains($0) } ?? false, "\(d.technique.rawValue) \(d.values.string)")
            let shown = Set(s.highlights.filter { $0.digit != 0 && $0.role != .ghost }.map(\.digit))
            if shown.count == 1 { #expect(digit == shown.first) }
        }
    }

    /// Unique Rectangle Type 4 is spotted by the digit locked into the roof, not the one removed.
    @Test func uniqueRectangle4PicksTheLockedDigit() {
        let urs = Self.drills.filter { $0.technique == .uniqueRectangle4 }
        #expect(!urs.isEmpty)
        for d in urs {
            guard let s = d.step(), let digit = s.patternDigit(in: d.board) else { continue }
            #expect(!s.eliminations.contains { $0.digit == digit }, "\(d.values.string)")
        }
    }

    /// A hidden pair is spotted by its two digits, which have two spots each in the house.
    @Test func hiddenPairPicksAPairDigit() {
        for d in Self.drills where d.technique == .hiddenPair {
            guard let s = d.step(), let digit = s.patternDigit(in: d.board), let h = s.houses.first else { continue }
            #expect(Geometry.houses[h].filter { d.board.isEmpty($0) && d.board.has($0, digit) }.count == 2)
        }
    }
}
