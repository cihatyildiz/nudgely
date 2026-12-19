import Foundation

public struct DayHealth: Equatable, Sendable {
    public var meetingCount: Int
    public var freeTime: TimeInterval
    public var backToBackCount: Int
    /// Meetings that clash with another meeting.
    public var overlapCount: Int

    public init(meetingCount: Int, freeTime: TimeInterval, backToBackCount: Int, overlapCount: Int = 0) {
        self.meetingCount = meetingCount
        self.freeTime = freeTime
        self.backToBackCount = backToBackCount
        self.overlapCount = overlapCount
    }

    public var summary: String {
        let meetings = meetingCount == 1 ? "1 meeting" : "\(meetingCount) meetings"
        let free = DurationText.hoursMinutes(freeTime) + " free"
        var warnings: [String] = []
        if overlapCount >= 2 { warnings.append("\(overlapCount) overlapping") }
        if backToBackCount >= 2 { warnings.append("\(backToBackCount) back-to-back") }
        if warnings.isEmpty { return "\(meetings) · \(free)" }
        return "\(meetings) · \(free) · ⚠︎ " + warnings.joined(separator: " · ")
    }
}

public enum DurationText {
    public static func hoursMinutes(_ interval: TimeInterval) -> String {
        let minutes = max(0, Int((interval / 60).rounded()))
        let hours = minutes / 60
        let leftover = minutes % 60
        if hours > 0 && leftover > 0 { return "\(hours)h \(leftover)m" }
        if hours > 0 { return "\(hours)h" }
        return "\(leftover)m"
    }
}

public enum DayHealthCalculator {
    /// Free time is the full working window minus timed meetings. All-day events are not meetings and do not consume it.
    public static func evaluate(
        events: [CalendarEvent],
        day: Date,
        hours: WorkingHours,
        calendar: Calendar
    ) -> DayHealth {
        guard let window = WorkingWindow.interval(on: day, hours: hours, now: nil, calendar: calendar) else {
            return DayHealth(meetingCount: 0, freeTime: 0, backToBackCount: 0)
        }
        let meetings = timedMeetings(events, overlapping: window, hours: hours)
            .sorted { $0.start < $1.start }
        let busy = meetings.map { DateInterval(start: max($0.start, window.start), end: min($0.end, window.end)) }
        let free = AvailabilityMath.freeDuration(window: window, busy: busy)
        return DayHealth(
            meetingCount: meetings.count,
            freeTime: free,
            backToBackCount: backToBackCount(meetings),
            overlapCount: EventOverlaps.ids(in: meetings).count
        )
    }

    static func timedMeetings(
        _ events: [CalendarEvent],
        overlapping window: DateInterval,
        hours: WorkingHours
    ) -> [CalendarEvent] {
        events.filter { event in
            guard !event.isAllDay, event.myStatus != .declined else { return false }
            if event.myStatus == .tentative && !hours.tentativeAsBusy { return false }
            return event.start < window.end && event.end > window.start
        }
    }

    static func backToBackCount(_ meetings: [CalendarEvent]) -> Int {
        let sorted = meetings.sorted { lhs, rhs in
            if lhs.start != rhs.start { return lhs.start < rhs.start }
            return lhs.end < rhs.end
        }
        var involved: Set<String> = []
        guard sorted.count >= 2 else { return 0 }
        for index in 1..<sorted.count {
            let gap = sorted[index].start.timeIntervalSince(sorted[index - 1].end)
            // A negative gap is an overlap, counted separately.
            if gap >= 0 && gap < 5 * 60 {
                involved.insert(sorted[index - 1].id)
                involved.insert(sorted[index].id)
            }
        }
        return involved.count
    }
}
