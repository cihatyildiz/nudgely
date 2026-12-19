import Foundation

public struct MonthDayCell: Equatable, Sendable, Identifiable {
    public var date: Date
    public var isToday: Bool
    public var isInMonth: Bool
    public var colors: [String]
    public var id: TimeInterval { date.timeIntervalSinceReferenceDate }

    public init(date: Date, isToday: Bool, isInMonth: Bool, colors: [String]) {
        self.date = date
        self.isToday = isToday
        self.isInMonth = isInMonth
        self.colors = colors
    }
}

public struct MonthGridModel: Equatable, Sendable {
    public var title: String
    public var days: [MonthDayCell]

    public init(title: String, days: [MonthDayCell]) {
        self.title = title
        self.days = days
    }
}

public enum MonthGrid {
    public static func make(
        month: Date,
        events: [CalendarEvent],
        now: Date,
        calendar: Calendar
    ) -> MonthGridModel {
        let monthStart = calendar.date(from: calendar.dateComponents([.year, .month], from: month)) ?? month
        let weekdayOfFirst = calendar.component(.weekday, from: monthStart)
        let leading = (weekdayOfFirst - calendar.firstWeekday + 7) % 7
        let gridStart = calendar.date(byAdding: .day, value: -leading, to: monthStart) ?? monthStart
        let visible = events.filter { $0.myStatus != .declined }

        var days: [MonthDayCell] = []
        days.reserveCapacity(42)
        for offset in 0..<42 {
            guard let date = calendar.date(byAdding: .day, value: offset, to: gridStart) else { continue }
            let dayEnd = calendar.date(byAdding: .day, value: 1, to: date) ?? date
            var colors: [String] = []
            let onDay = visible
                .filter { $0.start < dayEnd && $0.end > date }
                .sorted { $0.start < $1.start }
            for event in onDay where !colors.contains(event.calendarColorHex) {
                colors.append(event.calendarColorHex)
                if colors.count == 3 { break }
            }
            days.append(MonthDayCell(
                date: date,
                isToday: calendar.isDate(date, inSameDayAs: now),
                isInMonth: calendar.isDate(date, equalTo: monthStart, toGranularity: .month),
                colors: colors
            ))
        }

        let title = monthStart.formatted(
            Date.FormatStyle()
                .month(.wide)
                .year()
                .locale(calendar.locale ?? .current)
                .inTimeZone(calendar.timeZone)
        )
        return MonthGridModel(title: title, days: days)
    }
}
