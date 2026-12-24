import GameKit
import Testing
@testable import Snowdoku

struct GameCenterTests {
    /// Players without Game Center used to fill the metrics with errors.
    @Test func notBeingSignedInIsNoFailure() {
        // As GameKit hands them over, bridged from NSError.
        func gameKit(_ code: GKError.Code) -> any Error { NSError(domain: GKErrorDomain, code: code.rawValue) }
        #expect(!GameCenter.isFailure(gameKit(.notAuthenticated)))
        #expect(!GameCenter.isFailure(gameKit(.cancelled)))
        #expect(GameCenter.isFailure(gameKit(.communicationsFailure)))
        #expect(GameCenter.isFailure(NSError(domain: "GKInternalErrorDomain", code: 101)))
    }
}
