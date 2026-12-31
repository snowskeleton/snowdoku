import Aptabase
import Foundation

/// What became of each reminder (`Docs/reminders.md`). `arm` says whether it was sent or held back.
extension Metrics {
    /// `reminder_planned`, or `reminder_cancelled`: the player came by before it was due, or turned reminders off.
    static func reminder(_ what: String, _ r: Reminder) { track("reminder_\(what)", reminderProperties(r)) }

    /// The player is back after a reminder came due. Goes out for held ones too.
    static func reminderDue(_ r: Reminder, now: Date, allowed: Bool) {
        var p = reminderProperties(r)
        p["minutes"] = minutes(since: r, now)
        p["allowed"] = allowed ? "yes" : "no"
        track("reminder_due", p)
    }

    /// The player tapped one. Everything until they leave carries `from_reminder` (`visitReminder`).
    static func reminderOpened(_ r: Reminder) {
        visitReminder = r.kind.rawValue
        var p = reminderProperties(r)
        p["minutes"] = minutes(since: r, .now)
        track("reminder_opened", p)
    }

    static func reminderOfferAnswered(_ answer: String) { track("reminder_offer_answered", ["answer": answer]) }

    /// The system's prompt was answered.
    static func reminderPermission(granted: Bool, from source: String) {
        track("reminder_permission", ["granted": granted ? "yes" : "no", "from": source])
    }

    static func remindersSwitched(on: Bool, from source: String) { track(on ? "reminders_on" : "reminders_off", ["from": source]) }

    private static func minutes(since r: Reminder, _ now: Date) -> Int { max(0, Int(now.timeIntervalSince(r.fireAt) / 60)) }

    private static func reminderProperties(_ r: Reminder) -> [String: any Value] {
        ["kind": r.kind.rawValue, "step": r.step, "arm": r.held ? "held" : "sent", "day": r.day,
         "hour": Calendar.current.component(.hour, from: r.fireAt)]
    }
}
