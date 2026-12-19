import Foundation
import NudgelyCore

enum CalendarAccess: Equatable {
    case notDetermined
    case restricted
    case denied
    case fullAccess
}

enum CalendarServiceError: LocalizedError {
    case readOnly
    case missingCalendar
    case notFound
    case failed(String)

    var errorDescription: String? {
        switch self {
        case .readOnly:
            return "That calendar is read-only."
        case .missingCalendar:
            return "Choose a calendar you can edit."
        case .notFound:
            return "That item is no longer on the calendar."
        case .failed(let message):
            return message
        }
    }
}

struct NewEventDraft: Sendable {
    var title: String
    var start: Date
    var end: Date
    var isAllDay: Bool
    var calendarID: String?
    var location: String?
    var notes: String?
    var recurrence: QuickAddRecurrence?
}

/// New values for an existing event. `calendarID` is where it should end up.
struct EventEdit: Equatable, Sendable {
    var title: String
    var start: Date
    var end: Date
    var isAllDay: Bool
    var calendarID: String
    var location: String?
    var notes: String?
}

struct NewReminderDraft: Sendable {
    var title: String
    var due: Date?
    var timeSpecified: Bool
    var listID: String?
}

@MainActor
protocol CalendarService: AnyObject {
    var eventAccess: CalendarAccess { get }
    var reminderAccess: CalendarAccess { get }
    var changeHandler: (@MainActor () -> Void)? { get set }
    func refreshAccess()
    func requestEventAccess() async -> Bool
    func requestReminderAccess() async -> Bool
    func calendars() -> [CalendarInfo]
    /// The calendar new events go to when the user hasn't picked one (macOS's default calendar).
    func defaultEventCalendarID() -> String?
    func reminderLists() -> [CalendarInfo]
    func events(in interval: DateInterval) async -> [CalendarEvent]
    /// Returns the new occurrence's id.
    @discardableResult
    func createEvent(_ draft: NewEventDraft) throws -> String
    /// `calendarID` picks the right copy when the same invite sits on two calendars.
    func deleteEvent(id: String, calendarID: String) throws
    /// Saves `edit` onto the occurrence `id`. With `futureEvents`, a repeating event changes
    /// from this occurrence on; otherwise only this one. Returns the occurrence's id after the
    /// change (it includes the start time, so moving the event changes it).
    func updateEvent(id: String, calendarID: String, edit: EventEdit, futureEvents: Bool) throws -> String
    func openInCalendarApp(eventIdentifier: String)
    func reminders() async -> [ReminderItem]
    func completeReminder(id: String, completed: Bool) throws
    func createReminder(_ draft: NewReminderDraft) throws
}
