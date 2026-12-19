import Foundation
@testable import NudgelyCore

enum TestCalendars {
    static func make(timeZone: String, locale: String, firstWeekday: Int? = nil) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: timeZone) ?? TimeZone(secondsFromGMT: 0)!
        calendar.locale = Locale(identifier: locale)
        if let firstWeekday {
            calendar.firstWeekday = firstWeekday
        }
        return calendar
    }

    static let istanbul = make(timeZone: "Europe/Istanbul", locale: "en_GB", firstWeekday: 2)
    static let newYork = make(timeZone: "America/New_York", locale: "en_US", firstWeekday: 1)

    static func date(
        _ year: Int,
        _ month: Int,
        _ day: Int,
        _ hour: Int = 0,
        _ minute: Int = 0,
        calendar: Calendar
    ) -> Date {
        var parts = DateComponents()
        parts.calendar = calendar
        parts.timeZone = calendar.timeZone
        parts.year = year
        parts.month = month
        parts.day = day
        parts.hour = hour
        parts.minute = minute
        parts.second = 0
        return calendar.date(from: parts)!
    }
}

func sampleEvent(
    id: String,
    title: String = "Meeting",
    start: Date,
    end: Date? = nil,
    isAllDay: Bool = false,
    calendarID: String = "work",
    color: String = "3366CC",
    location: String? = nil,
    notes: String? = nil,
    url: String? = nil,
    status: AttendanceStatus = .accepted
) -> CalendarEvent {
    CalendarEvent(
        id: id,
        eventIdentifier: "series-\(id)",
        title: title,
        start: start,
        end: end ?? start.addingTimeInterval(30 * 60),
        isAllDay: isAllDay,
        calendarID: calendarID,
        calendarColorHex: color,
        location: location,
        notes: notes,
        url: url.flatMap(URL.init(string:)),
        myStatus: status,
        hasAttendees: status != .notInvited
    )
}
