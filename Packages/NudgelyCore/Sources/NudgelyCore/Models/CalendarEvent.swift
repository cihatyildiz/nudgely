import Foundation

public struct CalendarEvent: Identifiable, Hashable, Sendable {
    /// Unique per occurrence: calendar item external identifier plus the start timestamp.
    public let id: String
    /// EventKit identifier. Shared by every occurrence of a recurring event.
    public let eventIdentifier: String
    public var title: String
    public var start: Date
    public var end: Date
    public var isAllDay: Bool
    public var calendarID: String
    public var calendarColorHex: String
    public var location: String?
    public var notes: String?
    public var url: URL?
    public var myStatus: AttendanceStatus
    public var hasAttendees: Bool
    /// Part of a repeating series, so an edit can apply to this occurrence or the ones after it.
    public var isRecurring: Bool

    public init(
        id: String,
        eventIdentifier: String,
        title: String,
        start: Date,
        end: Date,
        isAllDay: Bool,
        calendarID: String,
        calendarColorHex: String,
        location: String?,
        notes: String?,
        url: URL?,
        myStatus: AttendanceStatus,
        hasAttendees: Bool,
        isRecurring: Bool = false
    ) {
        self.id = id
        self.eventIdentifier = eventIdentifier
        self.title = title
        self.start = start
        self.end = end
        self.isAllDay = isAllDay
        self.calendarID = calendarID
        self.calendarColorHex = calendarColorHex
        self.location = location
        self.notes = notes
        self.url = url
        self.myStatus = myStatus
        self.hasAttendees = hasAttendees
        self.isRecurring = isRecurring
    }
}
