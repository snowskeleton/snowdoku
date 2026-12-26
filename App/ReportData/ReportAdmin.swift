import Foundation
import Security

/// The developer's key to the report server's admin API, and so to Settings → Report Data.
///
/// The key is never in a release build. A Debug build (built from Xcode, where the key comes from the
/// gitignored `Config/Secrets.xcconfig`, written by `Scripts/report-admin-key.sh`) saves it to the iCloud Keychain at launch. Any build that
/// finds it there (Debug, TestFlight or App Store, on any device signed in to the same iCloud account)
/// shows the page. Nobody else can build the app with the key, so nobody else sees it.
@MainActor @Observable
final class ReportAdmin {
    static let shared = ReportAdmin()

    /// The key, nil on players' devices.
    private(set) var token: String?

    var isAvailable: Bool { token != nil }

    private static let service = "net.snowskeleton.snowdoku.report-admin"
    private static let account = "admin-token"

    /// Tests and UI tests never see the page, whatever the simulator's keychain holds.
    private static var isTesting: Bool {
        let env = ProcessInfo.processInfo.environment
        return env["XCTestConfigurationFilePath"] != nil || env["SNOWDOKU_NO_ANIMATIONS"] != nil
    }

    private init() {}

    /// Called once at launch: in a Debug build, saves the key; in any build, looks for it.
    func start() {
        guard !Self.isTesting else { return }
        #if DEBUG
        if let key = Self.builtInKey, key != Self.read() { Self.save(key) }
        #endif
        token = Self.read()
    }

    /// Removes the key from this device and iCloud. A Debug build's next launch brings it back.
    func forget() {
        SecItemDelete(Self.query(synchronizable: kSecAttrSynchronizableAny) as CFDictionary)
        token = nil
    }

    #if DEBUG
    /// `SNOWDOKU_REPORT_ADMIN_TOKEN` from `Config/Secrets.xcconfig`, through Info.plist. Empty (or
    /// the unexpanded variable) without that file.
    private static var builtInKey: String? {
        guard let key = Bundle.main.object(forInfoDictionaryKey: "SnowdokuReportAdminToken") as? String,
              !key.isEmpty, !key.hasPrefix("$(") else { return nil }
        return key
    }
    #endif

    private static func query(synchronizable: Any) -> [String: Any] {
        var q: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecAttrSynchronizable as String: synchronizable,
        ]
        #if os(macOS)
        // The iOS-style keychain, so the item can sync through iCloud like on iPhone.
        q[kSecUseDataProtectionKeychain as String] = true
        #endif
        return q
    }

    private static func read() -> String? {
        var q = query(synchronizable: kSecAttrSynchronizableAny)
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var out: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let data = out as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    private static func save(_ key: String) {
        SecItemDelete(query(synchronizable: kSecAttrSynchronizableAny) as CFDictionary)
        var q = query(synchronizable: kCFBooleanTrue as Any)
        q[kSecValueData as String] = Data(key.utf8)
        q[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        SecItemAdd(q as CFDictionary, nil)
    }
}
