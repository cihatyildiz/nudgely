import Foundation

public enum AgendaEntry: Equatable, Sendable, Identifiable {
    case event(CalendarEvent)
    case reminder(ReminderItem, overdue: Bool)

    public var id: String {
        switch self {
        case .event(let event):
            return "event:" + event.id
        case .reminder(let reminder, _):
            return "reminder:" + reminder.id
        }
    }
}

public struct AgendaDay: Equatable, Sendable, Identifiable {
    public enum Heading: Equatable, Sendable {
        case today
        case tomorrow
        case date
        case anytime
    }

    public var id: String
    public var heading: Heading
    public var dayStart: Date?
    public var title: String
    public var entries: [AgendaEntry]

    public init(id: String, heading: Heading, dayStart: Date?, title: String, entries: [AgendaEntry]) {
        self.id = id
        self.heading = heading
        self.dayStart = dayStart
        self.title = title
        self.entries = entries
    }
}

public struct Agenda: Equatable, Sendable {
    public var days: [AgendaDay]

    public init(days: [AgendaDay]) {
        self.days = days
    }
}

public enum AgendaBuilder {
    public static func build(
        events: [CalendarEvent],
        reminders: [ReminderItem] = [],
        now: Date,
        calendar: Calendar,
        dayCount: Int = 14,
        includeDeclined: Bool = false,
        visibleReminderListIDs: Set<String>? = nil,
        alwaysInclude day: Date? = nil
    ) -> Agenda {
        let today = calendar.startOfDay(for: now)
        let visibleEvents = events.filter { includeDeclined || $0.myStatus != .declined }
        let visibleReminders = reminders.filter { reminder in
            guard !reminder.isCompleted else { return false }
            if let lists = visibleReminderListIDs {
                return lists.contains(reminder.listID)
            }
            return true
        }

        // `offset` is the distance from today, or nil for a selected day outside the agenda window.
        func makeDay(_ dayStart: Date, offset: Int?) -> AgendaDay? {
            guard let dayEnd = calendar.date(byAdding: .day, value: 1, to: dayStart) else { return nil }
            var entries: [AgendaEntry] = visibleEvents
                .filter { $0.start < dayEnd && $0.end > dayStart }
                .map { .event($0) }

            // A past day carries no reminders: anything still open from it is already listed as overdue under Today.
            if dayStart >= today {
                for reminder in visibleReminders {
                    guard let due = reminder.due else { continue }
                    // A date-only reminder is due all day, so it's only overdue once its day is over.
                    let overdue = reminder.hasDueTime ? due < now : due < today
                    if offset == 0 && due < today {
                        entries.append(.reminder(reminder, overdue: true))
                    } else if due >= dayStart && due < dayEnd {
                        entries.append(.reminder(reminder, overdue: overdue))
                    }
                }
            }

            entries.sort { lhs, rhs in
                let left = sortKey(lhs)
                let right = sortKey(rhs)
                if left.rank != right.rank { return left.rank < right.rank }
                if left.time != right.time { return left.time < right.time }
                return lhs.id < rhs.id
            }

            return AgendaDay(
                id: dayID(dayStart, calendar: calendar),
                heading: heading(offset: offset),
                dayStart: dayStart,
                title: title(offset: offset, day: dayStart, calendar: calendar),
                entries: entries
            )
        }

        var days: [AgendaDay] = []
        for offset in 0..<dayCount {
            guard let dayStart = calendar.date(byAdding: .day, value: offset, to: today),
                  let built = makeDay(dayStart, offset: offset) else { continue }
            let forced = day.map { calendar.isDate(dayStart, inSameDayAs: $0) } ?? false
            if built.entries.isEmpty && offset != 0 && !forced { continue }
            days.append(built)
        }

        // A selected day before or after the window gets its own section, so picking it in the month grid lands somewhere.
        if let day {
            let selected = calendar.startOfDay(for: day)
            let windowEnd = calendar.date(byAdding: .day, value: dayCount, to: today) ?? today
            if selected < today, let built = makeDay(selected, offset: nil) {
                days.insert(built, at: 0)
            } else if selected >= windowEnd, let built = makeDay(selected, offset: nil) {
                days.append(built)
            }
        }

        let undated = visibleReminders
            .filter { $0.due == nil }
            .sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
            .map { AgendaEntry.reminder($0, overdue: false) }
        if !undated.isEmpty {
            days.append(AgendaDay(
                id: "anytime",
                heading: .anytime,
                dayStart: nil,
                title: "Anytime",
                entries: undated
            ))
        }
        return Agenda(days: days)
    }

    public static func dayID(_ date: Date, calendar: Calendar) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    private static func heading(offset: Int?) -> AgendaDay.Heading {
        if offset == 0 { return .today }
        if offset == 1 { return .tomorrow }
        return .date
    }

    private static func title(offset: Int?, day: Date, calendar: Calendar) -> String {
        if offset == 0 { return "Today" }
        if offset == 1 { return "Tomorrow" }
        return day.formatted(
            Date.FormatStyle()
                .weekday(.wide)
                .month(.abbreviated)
                .day()
                .locale(calendar.locale ?? .current)
                .inTimeZone(calendar.timeZone)
        )
    }

    private static func sortKey(_ entry: AgendaEntry) -> (rank: Int, time: Date) {
        switch entry {
        case .event(let event) where event.isAllDay:
            return (0, event.start)
        case .event(let event):
            return (1, event.start)
        case .reminder(let reminder, _):
            return (1, reminder.due ?? .distantPast)
        }
    }
}
