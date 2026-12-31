import Foundation

/// Works out the next reminders from the last time the player was here: the next day, day 3 and day 7, then
/// nothing until they're back. At most one a day, and never for a daily already solved.
enum ReminderPlan {
    static let days = [1, 3, 7]
    /// The share of reminders held back, to measure what the rest do. 0 ends the experiment.
    static let holdout = 0.25
    /// Minutes after midnight: 6 PM.
    static let standardTime = 18 * 60

    /// `previous` keeps its draws: planning again on every visit must not roll again. With `measured` false
    /// (analytics off) nothing is held back, since nobody would learn from it.
    static func make(now: Date, time: Int, solved: Set<String>, previous: [Reminder], measured: Bool,
                     calendar: Calendar = .current, draw: () -> Bool = { Double.random(in: 0..<1) < holdout }) -> [Reminder] {
        func date(_ offset: Int) -> Date? {
            calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: now))
                .flatMap { calendar.date(bySettingHour: time / 60, minute: time % 60, second: 0, of: $0) }
        }
        // Dailies change at midnight UTC, so an evening player may already have solved tomorrow's.
        func isOpen(_ offset: Int) -> Bool { date(offset).map { !solved.contains(DailySchedule.key(for: $0)) } ?? false }
        guard let first = (days[0]...days[0] + 2).first(where: isOpen) else { return [] }
        let offsets = [first] + days.dropFirst().filter { $0 > first && isOpen($0) }

        return offsets.enumerated().compactMap { i, offset in
            guard let fireAt = date(offset) else { return nil }
            let streak = DailyStreaks.current(solved, now: fireAt)
            var r = Reminder(kind: streak >= 2 ? .streak : .daily, step: i + 1, fireAt: fireAt,
                             day: dayKey(fireAt, calendar), held: false, counted: measured, streak: streak)
            if measured { r.held = previous.first { $0.isSameSlot(as: r) && $0.counted }?.held ?? draw() }
            return r
        }
    }

    private static func dayKey(_ date: Date, _ calendar: Calendar) -> String {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = calendar.timeZone
        let d = c.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", d.year!, d.month!, d.day!)
    }
}
