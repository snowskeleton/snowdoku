import Foundation
import Testing
@testable import Snowdoku

@MainActor
struct GiftTests {
    let code = "23456789abcdefgh"

    private func fresh() -> (Gift, UserDefaults) {
        let name = "GiftTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        return (Gift(defaults: defaults), defaults)
    }

    @Test func readsBothKindsOfLink() {
        #expect(Gift.code(from: URL(string: "https://reports.lyonslabs.net/gift/\(code)")!) == code)
        #expect(Gift.code(from: URL(string: "https://reports.lyonslabs.net/gift/\(code.uppercased())/")!) == code)
        #expect(Gift.code(from: URL(string: "snowdoku://gift/\(code)")!) == code)
        #expect(Gift.code(from: URL(string: "snowdoku://other/\(code)")!) == nil)
        #expect(Gift.code(from: URL(string: "https://reports.lyonslabs.net/privacy")!) == nil)
        #expect(Gift.code(from: URL(string: "https://reports.lyonslabs.net/gift/short")!) == nil)
        // 0, 1, i, l and o aren't in the alphabet.
        #expect(Gift.code(from: URL(string: "snowdoku://gift/0123456789abcdef")!) == nil)
    }

    @Test func lastsThroughItsLastDay() {
        let noon = ISO8601DateFormatter().date(from: "2027-03-20T12:00:00Z")!
        let grant = Gift.Grant(code: code, expires: "2027-03-20")
        #expect(Gift.isCurrent(grant, now: noon))
        #expect(!Gift.isCurrent(grant, now: noon.addingTimeInterval(12 * 3600)))
        #expect(Gift.isCurrent(Gift.Grant(code: code, expires: nil), now: .distantFuture))
    }

    @Test func grantedRemovesAdsAndIsRemembered() {
        let (gift, defaults) = fresh()
        #expect(!gift.isActive)
        gift.apply(.granted(.init(code: code, expires: nil)), code: code, announce: true)
        #expect(gift.isActive)
        #expect(gift.notice?.title == "Ads Removed")
        #expect(Gift(defaults: defaults).isActive)
    }

    @Test func revokedEndsTheGiftQuietly() {
        let (gift, defaults) = fresh()
        gift.apply(.granted(.init(code: code, expires: nil)), code: code, announce: false)
        gift.apply(.refused("revoked"), code: code, announce: false)
        #expect(!gift.isActive)
        #expect(gift.notice == nil)
        #expect(!Gift(defaults: defaults).isActive)
    }

    /// Opening the link this device already holds takes none of its uses: no redeem, just the alert again.
    @Test func reopeningAHeldLinkDoesNotRedeemAgain() {
        let (gift, _) = fresh()
        gift.apply(.granted(.init(code: code, expires: nil)), code: code, announce: false)
        #expect(gift.open(URL(string: "https://reports.lyonslabs.net/gift/\(code)")!))
        #expect(gift.notice?.title == "Ads Removed")
    }

    @Test func usedUpLinkSaysSo() {
        let (gift, _) = fresh()
        gift.apply(.refused("used up"), code: code, announce: true)
        #expect(!gift.isActive)
        #expect(gift.notice?.title == "Link Used Up")
    }

    @Test func aBadSecondLinkKeepsAWorkingGift() {
        let (gift, _) = fresh()
        gift.apply(.granted(.init(code: code, expires: nil)), code: code, announce: false)
        gift.apply(.refused("unknown"), code: "zzzzzzzzzzzzzzzz", announce: true)
        #expect(gift.isActive)
        #expect(gift.notice?.title == "Link Not Valid")
    }
}
