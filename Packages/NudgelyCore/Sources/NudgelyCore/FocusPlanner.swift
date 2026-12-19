import Foundation

/// What the user asked for when starting a focus session.
public enum FocusRequest: Equatable, Sendable {
    /// "focus": the default length.
    case standard
    /// "focus 25", "focus for 1h", "just 5".
    case minutes(Int)
    /// "focus until 3pm".
    case until(Date)
    /// "focus until standup": until the next meeting whose title starts with this.
    case untilEvent(String)
}

public enum FocusCommand {
    /// Reads focus commands typed in the command bar. Anything else returns nil.
    public static func parse(_ text: String, now: Date, calendar: Calendar) -> FocusRequest? {
        let input = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !input.isEmpty else { return nil }
        if matches(#"^(?:start\s+)?focus(?:\s+session)?$"#, input) != nil { return .standard }
        if let groups = matches(#"^(?:start\s+)?focus\s+(?:for\s+)?(\d{1,3})\s*(?:m|min|mins|minutes?)?$"#, input),
           let minutes = Int(groups[0]) {
            return .minutes(minutes)
        }
        if let groups = matches(#"^(?:start\s+)?focus\s+(?:for\s+)?(\d+(?:[.,]\d+)?)\s*(?:h|hr|hrs|hours?)$"#, input),
           let hours = Double(groups[0].replacingOccurrences(of: ",", with: ".")) {
            return .minutes(Int((hours * 60).rounded()))
        }
        if let groups = matches(#"^just\s+(\d{1,2})(?:\s*(?:m|min|mins|minutes?))?$"#, input),
           let minutes = Int(groups[0]) {
            return .minutes(minutes)
        }
        if let groups = matches(#"^(?:start\s+)?focus\s+until\s+(.+)$"#, input) {
            let target = groups[0].trimmingCharacters(in: .whitespaces)
            // A bare "3" is a clock time here, so read it the way "at 3" reads. "11:30" already is one.
            let isBareClock = target.range(of: #"^\d{1,2}$"#, options: .regularExpression) != nil
            let parsed = QuickAddParser.parse(isBareClock ? "at " + target : target, now: now, calendar: calendar)
            if parsed.specifiesTime, parsed.title.isEmpty, let start = parsed.start {
                return .until(start)
            }
            return .untilEvent(target)
        }
        return nil
    }

    private static func matches(_ pattern: String, _ text: String) -> [String]? {
        guard let expression = RegexCache.shared.expression(pattern) else { return nil }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        guard let found = expression.firstMatch(in: text, range: range) else { return nil }
        return (1..<max(1, found.numberOfRanges)).map { index in
            Range(found.range(at: index), in: text).map { String(text[$0]) } ?? ""
        }
    }
}

public struct FocusPlan: Equatable, Sendable {
    public var start: Date
    public var end: Date
    /// Set when the next meeting cut the session short ("until 10:55, before Standup").
    public var limitedBy: String?

    public init(start: Date, end: Date, limitedBy: String?) {
        self.start = start
        self.end = end
        self.limitedBy = limitedBy
    }

    public var duration: TimeInterval { end.timeIntervalSince(start) }
}

public enum FocusPlanResult: Equatable, Sendable {
    case plan(FocusPlan)
    /// Less than five minutes before the next meeting.
    case noRoom(nextTitle: String, minutesLeft: Int)
    /// "focus until x" named no upcoming meeting.
    case notFound(String)
}

/// Fits a focus session into the calendar: it always ends `buffer` before the next meeting,
/// so it never runs into one.
public enum FocusPlanner {
    public static let shortest: TimeInterval = 5 * 60

    public static func plan(
        _ request: FocusRequest,
        now: Date,
        events: [CalendarEvent],
        defaultMinutes: Int,
        buffer: TimeInterval,
        calendar: Calendar
    ) -> FocusPlanResult {
        let upcoming = events
            .filter { !$0.isAllDay && $0.myStatus != .declined && $0.start > now }
            .sorted { $0.start < $1.start }
        let next = upcoming.first
        let cap = next.map { $0.start.addingTimeInterval(-buffer) }

        var limitedBy: String?
        var end: Date
        switch request {
        case .standard:
            end = now.addingTimeInterval(TimeInterval(max(1, defaultMinutes) * 60))
        case .minutes(let minutes):
            end = now.addingTimeInterval(TimeInterval(max(1, minutes) * 60))
        case .until(let date):
            end = date
        case .untilEvent(let name):
            let wanted = TextFolding.fold(name)
            guard let target = upcoming.first(where: { TextFolding.fold($0.title).hasPrefix(wanted) }) else {
                return .notFound(name)
            }
            end = target.start.addingTimeInterval(-buffer)
            if target.id != next?.id, let cap, cap < end {
                end = cap
                limitedBy = next?.title
            } else {
                limitedBy = target.title
            }
        }
        if case .untilEvent = request {} else if let cap, cap < end {
            end = cap
            limitedBy = next?.title
        }
        // Whole minutes read better: "until 10:55", not "until 10:55:41".
        end = calendar.dateInterval(of: .minute, for: end)?.start ?? end
        guard end.timeIntervalSince(now) >= shortest else {
            let minutes = next.map { max(0, Int($0.start.timeIntervalSince(now) / 60)) } ?? 0
            return .noRoom(nextTitle: next?.title ?? "", minutesLeft: minutes)
        }
        return .plan(FocusPlan(start: now, end: end, limitedBy: limitedBy))
    }
}

/// Free stretches left today between meetings ("38 min free"), for the agenda's Focus buttons.
public enum FreeGaps {
    public static func today(
        events: [CalendarEvent],
        now: Date,
        calendar: Calendar,
        minimum: TimeInterval = 15 * 60
    ) -> [TimeSlot] {
        let endOfDay = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) ?? now
        let meetings = events
            .filter { !$0.isAllDay && $0.myStatus != .declined && $0.end > now && $0.start < endOfDay }
            .sorted { $0.start < $1.start }
        var cursor = now
        var gaps: [TimeSlot] = []
        for meeting in meetings {
            if meeting.start.timeIntervalSince(cursor) >= minimum {
                gaps.append(TimeSlot(start: cursor, end: meeting.start))
            }
            cursor = max(cursor, meeting.end)
        }
        return gaps
    }
}
