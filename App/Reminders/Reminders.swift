import Foundation
import Observation
import UserNotifications
#if os(iOS)
import UIKit
#else
import AppKit
#endif

/// Reminders to play the daily: local notifications, planned on the device each time the player is here
/// (`ReminderPlan`), with no server and no push token. Off until the player says yes to the offer
/// (`ReminderOfferView`, once, after a finished puzzle) or turns them on in Settings.
///
/// How they're measured, and how to read it: `Docs/reminders.md`.
@MainActor @Observable
final class Reminders: NSObject {
    static let shared = Reminders()

    static let wantedKey = "reminders"
    static let timeKey = "reminderTime"
    private static let allowedKey = "remindersAllowed"
    private static let offeredKey = "reminderOffered"
    private static let finishedKey = "reminderPuzzles"
    private static let planKey = "reminderPlan"

    /// The player's own switch.
    private(set) var isWanted: Bool
    private(set) var status: UNAuthorizationStatus = .notDetermined
    /// The offer is on screen.
    var isOffering = false
    /// A reminder was tapped; the first window to see it opens the daily (`takeOpenRequest`).
    private(set) var wantsDaily = false

    @ObservationIgnored private var plan: [Reminder]
    @ObservationIgnored private var visit = ForegroundTimer()
    @ObservationIgnored private weak var stats: StatsStore?
    private let defaults = UserDefaults.standard

    /// Off in tests, so no prompt gets in their way.
    static let isEnabled: Bool = {
        let env = ProcessInfo.processInfo.environment
        return env["XCTestConfigurationFilePath"] == nil && env["SNOWDOKU_NO_ANIMATIONS"] == nil
    }()

    private override init() {
        isWanted = defaults.bool(forKey: Self.wantedKey)
        plan = defaults.data(forKey: Self.planKey).flatMap { try? JSONDecoder().decode([Reminder].self, from: $0) } ?? []
        super.init()
    }

    var isAllowed: Bool { status != .denied && status != .notDetermined }
    /// The system's switch is off, so ours can't do anything.
    var isBlocked: Bool { status == .denied }
    var isOn: Bool { isWanted && isAllowed }
    /// `isOn` as last known, for the settings snapshot sent at launch, before the system has answered.
    static var wasOn: Bool { UserDefaults.standard.bool(forKey: wantedKey) && UserDefaults.standard.bool(forKey: allowedKey) }

    /// Minutes after midnight.
    var time: Int {
        get { access(keyPath: \.time); return defaults.object(forKey: Self.timeKey) as? Int ?? ReminderPlan.standardTime }
        set { withMutation(keyPath: \.time) { defaults.set(newValue, forKey: Self.timeKey) }; replan() }
    }

    /// Called from the app's init: the system hands over a tap that launched the app only to a delegate set
    /// by then. Before `Metrics.start`, so a visit's own events come after the reminders that led to it.
    func start(stats: StatsStore) {
        guard Self.isEnabled else { return }
        self.stats = stats
        UNUserNotificationCenter.current().delegate = self
        #if os(iOS)
        observe(UIApplication.didBecomeActiveNotification) { $0.entered() }
        observe(UIApplication.didEnterBackgroundNotification) { $0.left() }
        #else
        observe(NSApplication.didBecomeActiveNotification) { $0.entered() }
        observe(NSApplication.didResignActiveNotification) { $0.left() }
        #endif
    }

    private func observe(_ name: Notification.Name, _ action: @escaping @MainActor (Reminders) -> Void) {
        NotificationCenter.default.addObserver(forName: name, object: nil, queue: nil) { _ in
            MainActor.assumeIsolated { action(.shared) }
        }
    }

    // MARK: Visits

    private func entered() {
        guard visit.enter() else { return }
        let now = Date.now
        UNUserNotificationCenter.current().removeAllDeliveredNotifications()
        // What came due while the player was away, sent or held, and how long they took to come back.
        for r in plan where r.fireAt <= now && r.counted { Metrics.reminderDue(r, now: now, allowed: Self.wasOn) }
        plan.removeAll { $0.fireAt <= now }
        Task { await refreshStatus(); replan() }
    }

    private func left() {
        guard visit.leave() != nil else { return }
        replan()
    }

    /// The plan depends on the solved dailies.
    func dailySolved() { replan() }

    /// Plans again from now, and gives the system the ones to send.
    func replan() {
        guard Self.isEnabled else { return }
        let old = plan
        plan = isOn ? ReminderPlan.make(now: .now, time: time, solved: stats?.stats.dailyCompleted ?? [], previous: old, measured: Metrics.sends)
                    : []
        for r in old where r.counted && !plan.contains(where: { $0.isSameSlot(as: r) }) { Metrics.reminder("cancelled", r) }
        for r in plan where r.counted && !old.contains(where: { $0.counted && $0.isSameSlot(as: r) }) { Metrics.reminder("planned", r) }
        defaults.set(try? JSONEncoder().encode(plan), forKey: Self.planKey)

        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: ReminderPlan.days.indices.map { Self.id(step: $0 + 1) })
        for r in plan where !r.held {
            var when = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: r.fireAt)
            when.timeZone = .current
            send(r, id: Self.id(step: r.step), UNCalendarNotificationTrigger(dateMatching: when, repeats: false))
        }
    }

    private static func id(step: Int) -> String { "daily.\(step)" }

    private func send(_ r: Reminder, id: String, _ trigger: UNNotificationTrigger) {
        let content = UNMutableNotificationContent()
        content.title = r.title
        content.body = r.body
        content.sound = .default
        content.userInfo = ["reminder": (try? JSONEncoder().encode(r)) ?? Data()]
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }

    // MARK: Permission

    /// Picks up a change made in the system's settings.
    private func refreshStatus() async {
        status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
        let was = defaults.bool(forKey: Self.allowedKey)
        defaults.set(isAllowed, forKey: Self.allowedKey)
        if isWanted, was != isAllowed { Metrics.remindersSwitched(on: isAllowed, from: "system") }
    }

    /// Settings' switch, or yes to the offer: asks the system the first time.
    func setWanted(_ on: Bool, from source: String) async {
        isWanted = on
        defaults.set(on, forKey: Self.wantedKey)
        // Turned on here, they needn't be offered.
        if on { defaults.set(true, forKey: Self.offeredKey) }
        if on, status == .notDetermined {
            let granted: Bool
            do { granted = try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) } catch {
                Metrics.error(error)
                granted = false
            }
            status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
            defaults.set(isAllowed, forKey: Self.allowedKey)
            Metrics.reminderPermission(granted: granted, from: source)
        }
        if !on || isAllowed { Metrics.remindersSwitched(on: on, from: source) }
        replan()
    }

    /// Where the system keeps this app's notification switch.
    static var systemSettings: URL? {
        #if os(iOS)
        URL(string: UIApplication.openNotificationSettingsURLString)
        #else
        URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension?id=\(Bundle.main.bundleIdentifier ?? "")")
        #endif
    }

    // MARK: The offer

    /// The player finished a puzzle and left it. From the second one on, the reminders are offered, once ever.
    func puzzleLeft(_ game: Game?) async {
        guard Self.isEnabled, let game, game.isComplete, game.drill == nil, !game.isOnboarding else { return }
        let finished = defaults.integer(forKey: Self.finishedKey) + 1
        defaults.set(finished, forKey: Self.finishedKey)
        let before = stats?.stats.completed.values.reduce(0, +) ?? 0
        guard max(finished, before) >= 2, !defaults.bool(forKey: Self.offeredKey) else { return }
        await refreshStatus()
        guard status == .notDetermined else { return }
        offer()
    }

    func offer() {
        defaults.set(true, forKey: Self.offeredKey)
        isOffering = true
        Metrics.track("reminder_offer_shown")
    }

    // MARK: Taps

    /// Whether the daily is to be opened: true once per tap, so only one window does.
    func takeOpenRequest() -> Bool {
        defer { wantsDaily = false }
        return wantsDaily
    }

    private func opened(_ r: Reminder) {
        Metrics.reminderOpened(r)
        wantsDaily = true
    }

    #if DEBUG
    /// Sends the next reminder in a few seconds: leave the app to see it.
    func sendTest() {
        guard var r = plan.first else { return }
        r.fireAt = .now + 5
        send(r, id: "test", UNTimeIntervalNotificationTrigger(timeInterval: 5, repeats: false))
    }
    #endif
}

extension Reminders: UNUserNotificationCenterDelegate {
    /// Someone already playing needs no reminder.
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                            withCompletionHandler done: @escaping (UNNotificationPresentationOptions) -> Void) {
        done([])
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                            withCompletionHandler done: @escaping () -> Void) {
        if response.actionIdentifier == UNNotificationDefaultActionIdentifier,
           let data = response.notification.request.content.userInfo["reminder"] as? Data,
           let r = try? JSONDecoder().decode(Reminder.self, from: data) {
            // At once when possible, so the visit's first events already say where it came from.
            if Thread.isMainThread { MainActor.assumeIsolated { opened(r) } } else { DispatchQueue.main.async { self.opened(r) } }
        }
        done()
    }
}
