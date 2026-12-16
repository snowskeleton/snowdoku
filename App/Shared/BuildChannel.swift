import Foundation
import StoreKit

/// Which build this is: "debug" (built from Xcode), "testflight", "app_store", or "unknown". Metrics
/// tags `app_started` with it, and solve reports carry it (`SolveReport.channel`), so the developer's
/// own reports can be told from players'.
@MainActor
enum BuildChannel {
    /// Known at once from the receipt; `resolve()` (called at launch by `Metrics.start`) checks it
    /// with AppTransaction.
    static private(set) var current: String = fromReceipt

    /// Asks AppTransaction, falling back to the receipt, and remembers the answer in `current`.
    static func resolve() async -> String {
        #if !DEBUG
        if let result = try? await AppTransaction.shared {
            switch result {
            case .verified(let t), .unverified(let t, _): current = t.environment == .production ? "app_store" : "testflight"
            }
        }
        #endif
        return current
    }

    private static var fromReceipt: String {
        #if DEBUG
        "debug"
        #else
        // AppTransaction can fail (it did on a TestFlight build 18). The receipt's file name still
        // tells them apart: TestFlight installs get a sandbox receipt. The API is deprecated but
        // still filled in, and it's only a fallback.
        Bundle.main.appStoreReceiptURL.map { $0.lastPathComponent == "sandboxReceipt" ? "testflight" : "app_store" } ?? "unknown"
        #endif
    }
}
