import Foundation

/// A day's meetings as plain text, for "Copy today's agenda".
///
///     Friday, December 18
///     • All day — Offsite
///     • 9:30–9:45 AM — Standup
public enum AgendaText {
    public static func format(day: Date, events: [CalendarEvent], calendar: Calendar, use24Hour: Bool?) -> String {
        let start = calendar.startOfDay(for: day)
        let end = calendar.date(byAdding: .day, value: 1, to: start) ?? start
        var heading = Date.FormatStyle().weekday(.wide).month(.wide).day()
        heading.locale = calendar.locale ?? .current
        heading.timeZone = calendar.timeZone
        let todays = events
            .filter { $0.myStatus != .declined && $0.start < end && $0.end > start }
            .sorted { lhs, rhs in
                if lhs.isAllDay != rhs.isAllDay { return lhs.isAllDay }
                return lhs.start < rhs.start
            }
        var lines = [day.formatted(heading)]
        if todays.isEmpty {
            lines.append("No meetings")
        }
        for event in todays {
            if event.isAllDay {
                lines.append("• All day — \(event.title)")
            } else {
                let from = ClockFormat.string(event.start, calendar: calendar, use24Hour: use24Hour)
                let to = ClockFormat.string(event.end, calendar: calendar, use24Hour: use24Hour)
                lines.append("• \(from)–\(to) — \(event.title)")
            }
        }
        return lines.joined(separator: "\n")
    }
}
