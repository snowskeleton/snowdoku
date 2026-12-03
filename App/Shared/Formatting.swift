import Foundation

/// "4:07", or "1:02:09" past an hour.
func formatTime(_ seconds: Double) -> String {
    Duration.seconds(Int(seconds)).formatted(.time(pattern: seconds >= 3600 ? .hourMinuteSecond : .minuteSecond))
}

/// "1 time", "21 times": a count with its noun agreeing. Plain English pluralisation, used for
/// every count shown on screen. (Foundation's `^[…](inflect: true)` only works when the text goes
/// through `LocalizedStringKey`; built into a `String`, the markup reached the screen raw.)
func counted(_ n: Int, _ singular: String, _ plural: String? = nil) -> String {
    "\(n.formatted()) \(n == 1 ? singular : plural ?? singular + "s")"
}
