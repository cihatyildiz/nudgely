import Foundation

public enum CountdownFormatter {
    /// Compact countdown until a start: "45m", "1h 20m", "2h", "now".
    public static func upcoming(from now: Date, to start: Date) -> String {
        compact(seconds: start.timeIntervalSince(now), suffix: nil)
    }

    /// Minutes rounded up, so a timer never reads "0m" while time is left: "18m", "1h 5m", "<1m".
    public static func compactMinutes(_ seconds: TimeInterval) -> String {
        guard seconds > 0 else { return "0m" }
        let minutes = Int((seconds / 60).rounded(.up))
        if minutes < 60 { return "\(minutes)m" }
        return minutes % 60 == 0 ? "\(minutes / 60)h" : "\(minutes / 60)h \(minutes % 60)m"
    }

    /// Time left in an event that has already started: "12m left", "1h 5m left", "now".
    public static func remaining(from now: Date, to end: Date) -> String {
        compact(seconds: end.timeIntervalSince(now), suffix: " left")
    }

    private static func compact(seconds: TimeInterval, suffix: String?) -> String {
        if seconds < 60 {
            return "now"
        }
        let minutes = Int((seconds / 60).rounded())
        let body: String
        if minutes < 60 {
            body = "\(minutes)m"
        } else {
            let hours = minutes / 60
            let leftover = minutes % 60
            body = leftover == 0 ? "\(hours)h" : "\(hours)h \(leftover)m"
        }
        if let suffix {
            return body + suffix
        }
        return body
    }
}

public enum MenuBarClock {
    /// Next fire aligned to a :00 or :30 boundary strictly after `now`.
    public static func nextFire(after now: Date, calendar: Calendar) -> Date {
        let parts = calendar.dateComponents([.second, .nanosecond], from: now)
        let second = parts.second ?? 0
        let nano = parts.nanosecond ?? 0
        let into = second % 30
        let remainder: TimeInterval
        if into == 0 && nano == 0 {
            remainder = 30
        } else {
            remainder = TimeInterval(30 - into) - TimeInterval(nano) / 1_000_000_000
        }
        return now.addingTimeInterval(remainder)
    }
}
