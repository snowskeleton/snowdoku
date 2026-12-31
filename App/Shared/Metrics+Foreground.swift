import Aptabase
import Foundation
#if os(iOS)
import UIKit
#else
import AppKit
#endif

/// `app_foregrounded` and `app_backgrounded` (with the `seconds` between them) bracket every visit,
/// so a session's length covers the time spent playing, which sends no other events.
///
/// On iOS a visit ends in the background, not when merely inactive (Control Center, a call banner).
/// On the Mac it ends when another app comes to the front, which also stops the game clock.
extension Metrics {
    private static var timer = ForegroundTimer()

    static func observeForeground() {
        #if os(iOS)
        // Not willEnterForeground: becoming active also covers the launch itself, and never
        // happens when the system launches the app in the background.
        observe(UIApplication.didBecomeActiveNotification) { entered() }
        observe(UIApplication.didEnterBackgroundNotification) { if left() { sendBeforeSuspension() } }
        #else
        observe(NSApplication.didBecomeActiveNotification) { entered() }
        observe(NSApplication.didResignActiveNotification) { left() }
        observe(NSApplication.willTerminateNotification) { if left() { sendBeforeQuitting() } }
        #endif
    }

    /// Analytics was just turned on: the time before that is not ours to report.
    static func restartForegroundTimer() { timer.restart() }

    private static func observe(_ name: Notification.Name, _ action: @escaping @MainActor () -> Void) {
        NotificationCenter.default.addObserver(forName: name, object: nil, queue: nil) { _ in
            // The system posts these on the main thread; handling them at once keeps them in order.
            MainActor.assumeIsolated(action)
        }
    }

    private static func entered() {
        guard timer.enter() else { return }
        track("app_foregrounded")
        #if os(iOS)
        activeDay()
        #endif
    }

    /// Whether a visit ended.
    @discardableResult private static func left() -> Bool {
        guard let seconds = timer.leave() else { return false }
        track("app_backgrounded", ["seconds": seconds])
        visitReminder = nil
        return true
    }

    /// `trackEvent` queues the event on a task of its own with nothing to await, so give it a moment
    /// to land before flushing. (The SDK's own flush on backgrounding can run before it does.) The
    /// queue is only in memory: an event still in it when the app is killed is gone.
    private nonisolated static func flushSoon() async {
        try? await Task.sleep(for: .milliseconds(200))
        await Aptabase.shared.flush()
    }

    #if os(iOS)
    /// Keeps the app running until the queue is sent.
    private static func sendBeforeSuspension() {
        guard sends else { return }
        let app = UIApplication.shared
        var id = UIBackgroundTaskIdentifier.invalid
        func end() {
            guard id != .invalid else { return }
            app.endBackgroundTask(id)
            id = .invalid
        }
        id = app.beginBackgroundTask(withName: "metrics") { MainActor.assumeIsolated { end() } }
        Task {
            await flushSoon()
            end()
        }
    }
    #else
    /// Holds quitting for the send, a second at most.
    private static func sendBeforeQuitting() {
        guard sends else { return }
        let sent = DispatchSemaphore(value: 0)
        Task.detached {
            await flushSoon()
            sent.signal()
        }
        _ = sent.wait(timeout: .now() + 1)
    }
    #endif
}
