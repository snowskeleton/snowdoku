import Foundation

/// One reminder to play the daily, planned ahead (`ReminderPlan`) and handed to the system, or held back.
struct Reminder: Codable, Equatable {
    enum Kind: String, Codable {
        case daily
        /// The player has a daily streak that this day's puzzle would keep.
        case streak
    }

    var kind: Kind
    /// The first, second or third in a row since the player was last here.
    var step: Int
    var fireAt: Date
    /// The player's calendar day it's for, as `2027-01-03`.
    var day: String
    /// Drawn at random not to be sent, so the reminders that are can be compared with none (`Docs/reminders.md`).
    var held: Bool
    /// `reminder_planned` went out for it, so what becomes of it is reported too.
    var counted: Bool
    /// Days in the streak, for `streak`.
    var streak = 0

    var title: String { kind == .streak ? "\(streak)-day streak" : "Daily" }
    var body: String {
        let level = DailySchedule.difficulty(for: fireAt).name
        return kind == .streak ? "Keep it going with today's \(level) puzzle." : "Today's puzzle is \(level)."
    }

    /// Both are the same place in the plan, so the draw stands.
    func isSameSlot(as other: Reminder) -> Bool { day == other.day && step == other.step }
}
