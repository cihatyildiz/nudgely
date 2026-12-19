import Foundation

public enum NextEventSelector {
    /// The in-progress timed event, otherwise the soonest timed, non-declined event starting within `withinHours`.
    public static func next(
        in events: [CalendarEvent],
        now: Date,
        withinHours: Double,
        calendar: Calendar
    ) -> CalendarEvent? {
        let eligible = events.filter { event in
            !event.isAllDay && event.myStatus != .declined && event.end > now
        }
        let inProgress = eligible.filter { $0.start <= now }
        if let current = inProgress.min(by: { lhs, rhs in
            if lhs.end != rhs.end { return lhs.end < rhs.end }
            return lhs.start < rhs.start
        }) {
            return current
        }
        let horizon = now.addingTimeInterval(withinHours * 3600)
        let upcoming = eligible.filter { $0.start > now && $0.start <= horizon }
        return upcoming.min { lhs, rhs in
            if lhs.start != rhs.start { return lhs.start < rhs.start }
            return lhs.end < rhs.end
        }
    }

    /// Current meeting first, otherwise the soonest one that starts within `within` and has a join link.
    public static func joinCandidate(
        in events: [CalendarEvent],
        now: Date,
        within: TimeInterval = 10 * 60,
        extraDomains: [String] = []
    ) -> CalendarEvent? {
        let horizon = now.addingTimeInterval(within)
        let upcoming = events.filter { event in
            !event.isAllDay && event.myStatus != .declined && event.end > now && event.start <= horizon
        }
        let current = upcoming.filter { $0.start <= now }.sorted { $0.start > $1.start }
        let later = upcoming.filter { $0.start > now }.sorted { $0.start < $1.start }
        return (current + later).first { event in
            MeetingLinkDetector.detect(
                url: event.url,
                location: event.location,
                notes: event.notes,
                extraDomains: extraDomains
            ).primary != nil
        }
    }
}

public enum MenuBarStyle: String, Equatable, Sendable, Codable {
    case icon
    case title
    case countdown
}

public struct MenuBarContent: Equatable, Sendable {
    public var text: String?
    public var accessibilityLabel: String

    public init(text: String?, accessibilityLabel: String) {
        self.text = text
        self.accessibilityLabel = accessibilityLabel
    }
}

public enum MenuBarContentMaker {
    public static func make(
        events: [CalendarEvent],
        now: Date,
        calendar: Calendar,
        style: MenuBarStyle,
        withinHours: Double,
        titleLimit: Int
    ) -> MenuBarContent {
        guard let event = NextEventSelector.next(
            in: events,
            now: now,
            withinHours: withinHours,
            calendar: calendar
        ) else {
            return MenuBarContent(text: nil, accessibilityLabel: "Nudgely, nothing coming up")
        }
        let title = truncate(event.title, limit: titleLimit)
        let inProgress = event.start <= now && event.end > now
        let countdown = inProgress
            ? CountdownFormatter.remaining(from: now, to: event.end)
            : CountdownFormatter.upcoming(from: now, to: event.start)
        let spoken = inProgress
            ? "Now: \(event.title), \(countdown)"
            : "\(event.title), \(countdown)"
        switch style {
        case .icon:
            return MenuBarContent(text: nil, accessibilityLabel: spoken)
        case .title:
            let text = inProgress ? "now: \(title)" : title
            return MenuBarContent(text: text, accessibilityLabel: spoken)
        case .countdown:
            let text = inProgress ? "now: \(title), \(countdown)" : "\(title) \(countdown)"
            return MenuBarContent(text: text, accessibilityLabel: spoken)
        }
    }

    public static func truncate(_ title: String, limit: Int) -> String {
        guard limit > 0 else { return "" }
        if title.count <= limit { return title }
        if limit == 1 { return "…" }
        return String(title.prefix(limit - 1)) + "…"
    }
}
