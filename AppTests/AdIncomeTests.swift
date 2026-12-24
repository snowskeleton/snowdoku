import Foundation
import Testing
@testable import Snowdoku

@MainActor
struct AdIncomeTests {
    /// Off by a factor here and every income chart is wrong.
    @Test func earningsBecomeMillionths() {
        #expect(AdIncome.micros(NSDecimalNumber(string: "0.0007")) == 700)
        #expect(AdIncome.micros(NSDecimalNumber(string: "1.5")) == 1_500_000)
        #expect(AdIncome.micros(.zero) == 0)
    }
}
