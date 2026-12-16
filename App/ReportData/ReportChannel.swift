import Foundation

/// Which reports Report Data shows, by the build that sent them (`BuildChannel`).
enum ReportChannel: String, CaseIterable, Identifiable {
    case all, debug, testflight, appStore = "app_store", none

    var id: Self { self }

    var name: String {
        switch self {
        case .all: "All"
        case .debug: "Debug"
        case .testflight: "TestFlight"
        case .appStore: "App Store"
        case .none: "Not sent"
        }
    }

    /// A channel as the server names it, for display: nil is a report from before schema 4.
    static func name(of raw: String?) -> String {
        guard let raw else { return Self.none.name }
        return Self(rawValue: raw)?.name ?? raw
    }

    var query: [URLQueryItem] { self == .all ? [] : [URLQueryItem(name: "channel", value: rawValue)] }
}
