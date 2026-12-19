import Foundation
import NudgelyCore

@MainActor
final class MockCalendarService: CalendarService {
    var eventAccess: CalendarAccess
    var reminderAccess: CalendarAccess
    var changeHandler: (@MainActor () -> Void)?

    private var eventItems: [CalendarEvent]
    private var reminderItems: [ReminderItem]
    private let calendarItems: [CalendarInfo]
    private let lists: [CalendarInfo]
    private let calendar: Calendar
    private let anchor: Date

    init(now: Date = Date(), access: CalendarAccess = .fullAccess, stressCount: Int = 0) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        calendar.locale = .current
        self.calendar = calendar
        self.anchor = calendar.startOfDay(for: now)
        self.eventAccess = access
        self.reminderAccess = access
        let work = CalendarInfo(id: "work", title: "Work", colorHex: "3366CC", sourceTitle: "iCloud", allowsModifications: true)
        let personal = CalendarInfo(id: "personal", title: "Personal", colorHex: "34A853", sourceTitle: "iCloud", allowsModifications: true)
        let focus = CalendarInfo(id: "focus", title: "Focus", colorHex: "7C5CBF", sourceTitle: "iCloud", allowsModifications: true)
        calendarItems = [work, personal, focus]
        lists = [CalendarInfo(id: "reminders", title: "Reminders", colorHex: "E67E22", sourceTitle: "iCloud", allowsModifications: true)]
        if stressCount > 0 {
            eventItems = Self.stress(count: stressCount, anchor: anchor, calendar: calendar)
        } else {
            eventItems = Self.week(anchor: anchor, calendar: calendar)
        }
        reminderItems = Self.reminders(anchor: anchor, calendar: calendar)
    }

    func refreshAccess() {}

    /// Tests use this to add an exact copy of an event, such as one invite on two calendars.
    func insert(_ event: CalendarEvent) {
        eventItems.append(event)
        changeHandler?()
    }

    func requestEventAccess() async -> Bool {
        eventAccess = .fullAccess
        changeHandler?()
        return true
    }

    func requestReminderAccess() async -> Bool {
        reminderAccess = .fullAccess
        changeHandler?()
        return true
    }

    func calendars() -> [CalendarInfo] { calendarItems }
    /// Matches `createEvent`, which saves to "focus" when no calendar is given.
    func defaultEventCalendarID() -> String? { "focus" }
    func reminderLists() -> [CalendarInfo] { lists }

    func events(in interval: DateInterval) async -> [CalendarEvent] {
        eventItems.filter { $0.end > interval.start && $0.start < interval.end }
    }

    @discardableResult
    func createEvent(_ draft: NewEventDraft) throws -> String {
        let calendarID = draft.calendarID ?? "focus"
        guard calendarItems.first(where: { $0.id == calendarID })?.allowsModifications != false else {
            throw CalendarServiceError.readOnly
        }
        let start = draft.start
        let id = "mock-\(UUID().uuidString)"
        eventItems.append(CalendarEvent(
            id: id,
            eventIdentifier: "mock-event",
            title: draft.title,
            start: start,
            end: draft.end,
            isAllDay: draft.isAllDay,
            calendarID: calendarID,
            calendarColorHex: calendarItems.first { $0.id == calendarID }?.colorHex ?? "7C5CBF",
            location: draft.location,
            notes: draft.notes,
            url: nil,
            myStatus: .notInvited,
            hasAttendees: false
        ))
        changeHandler?()
        return id
    }

    func deleteEvent(id: String, calendarID: String) throws {
        guard let index = eventItems.firstIndex(where: { $0.id == id && $0.calendarID == calendarID }) else { throw CalendarServiceError.notFound }
        eventItems.remove(at: index)
        changeHandler?()
    }

    func updateEvent(id: String, calendarID: String, edit: EventEdit, futureEvents: Bool) throws -> String {
        guard let index = eventItems.firstIndex(where: { $0.id == id && $0.calendarID == calendarID }) else {
            throw CalendarServiceError.notFound
        }
        guard let target = calendarItems.first(where: { $0.id == edit.calendarID }), target.allowsModifications else {
            throw CalendarServiceError.readOnly
        }
        var event = eventItems[index]
        event.title = edit.title
        event.start = edit.start
        event.end = edit.end
        event.isAllDay = edit.isAllDay
        event.calendarID = target.id
        event.calendarColorHex = target.colorHex
        event.location = edit.location
        event.notes = edit.notes
        eventItems[index] = event
        changeHandler?()
        return event.id
    }

    func openInCalendarApp(eventIdentifier: String) {}

    func reminders() async -> [ReminderItem] {
        reminderItems.filter { !$0.isCompleted }
    }

    func completeReminder(id: String, completed: Bool) throws {
        guard let index = reminderItems.firstIndex(where: { $0.id == id }) else { throw CalendarServiceError.notFound }
        reminderItems[index].isCompleted = completed
        changeHandler?()
    }

    func createReminder(_ draft: NewReminderDraft) throws {
        reminderItems.append(ReminderItem(
            id: "mock-reminder-\(UUID().uuidString)",
            title: draft.title,
            due: draft.due,
            isCompleted: false,
            listID: draft.listID ?? "reminders",
            listColorHex: "E67E22"
        ))
        changeHandler?()
    }

    private static func week(anchor: Date, calendar: Calendar) -> [CalendarEvent] {
        func at(_ day: Int, _ hour: Int, _ minute: Int, length: TimeInterval = 30 * 60) -> (Date, Date) {
            let start = calendar.date(byAdding: .day, value: day, to: anchor)!.addingTimeInterval(TimeInterval(hour * 3600 + minute * 60))
            return (start, start.addingTimeInterval(length))
        }
        let standupToday = at(0, 9, 30, length: 15 * 60)
        let standupTomorrow = at(1, 9, 30, length: 15 * 60)
        let planning = at(0, 10, 0, length: 60 * 60)
        let design = at(0, 10, 30, length: 60 * 60)
        let sync = at(0, 13, 0)
        let review = at(0, 13, 30)
        let lunch = at(0, 12, 0, length: 60 * 60)
        let meet = at(0, 15, 0, length: 45 * 60)
        let teams = at(1, 11, 0, length: 45 * 60)
        let allDayStart = anchor
        let allDayEnd = calendar.date(byAdding: .day, value: 2, to: anchor)!
        return [
            make("stand-1", "Standup", standupToday, calendarID: "work", color: "3366CC", url: "https://zoom.us/j/111?pwd=standup", recurring: true),
            make("stand-2", "Standup", standupTomorrow, calendarID: "work", color: "3366CC", url: "https://zoom.us/j/111?pwd=standup", recurring: true),
            make("plan", "Planning", planning, calendarID: "work", color: "3366CC"),
            make("design", "Design review", design, calendarID: "work", color: "3366CC", location: "https://meet.google.com/abc-defg-hij"),
            make("sync", "Customer sync", sync, calendarID: "work", color: "3366CC"),
            make("review", "Spec review", review, calendarID: "work", color: "3366CC"),
            make("lunch", "Optional lunch", lunch, calendarID: "personal", color: "34A853", status: .declined),
            make("meet", "Design critique", meet, calendarID: "personal", color: "34A853", notes: "Dial-in +1 234-555-0100 PIN 999\nhttps://teams.microsoft.com/l/meetup-join/19%3Ameeting/0"),
            make("teams", "Vendor call", teams, calendarID: "work", color: "3366CC", notes: "https://teams.live.com/meet/555"),
            CalendarEvent(
                id: "offsite",
                eventIdentifier: "offsite",
                title: "Offsite",
                start: allDayStart,
                end: allDayEnd,
                isAllDay: true,
                calendarID: "personal",
                calendarColorHex: "34A853",
                location: nil,
                notes: nil,
                url: nil,
                myStatus: .accepted,
                hasAttendees: false
            )
        ]
    }

    private static func reminders(anchor: Date, calendar: Calendar) -> [ReminderItem] {
        let yesterday = calendar.date(byAdding: .day, value: -1, to: anchor)!.addingTimeInterval(18 * 3600)
        let tonight = anchor.addingTimeInterval(18 * 3600)
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: anchor)!.addingTimeInterval(8 * 3600)
        return [
            ReminderItem(id: "overdue", title: "Send invoice", due: yesterday, isCompleted: false, listID: "reminders", listColorHex: "E67E22"),
            ReminderItem(id: "milk", title: "Buy milk", due: tonight, isCompleted: false, listID: "reminders", listColorHex: "E67E22"),
            ReminderItem(id: "pack", title: "Pack bag", due: tomorrow, isCompleted: false, listID: "reminders", listColorHex: "E67E22"),
            ReminderItem(id: "paper", title: "Read the paper", due: nil, isCompleted: false, listID: "reminders", listColorHex: "E67E22")
        ]
    }

    private static func stress(count: Int, anchor: Date, calendar: Calendar) -> [CalendarEvent] {
        (0..<count).map { index in
            let day = index % 14
            let minutes = (index * 37) % (10 * 60)
            let start = calendar.date(byAdding: .day, value: day, to: anchor)!.addingTimeInterval(TimeInterval(8 * 3600 + minutes * 60))
            return make("stress-\(index)", "Event \(index + 1)", (start, start.addingTimeInterval(30 * 60)), calendarID: "work", color: "3366CC")
        }
    }

    private static func make(
        _ id: String,
        _ title: String,
        _ span: (Date, Date),
        calendarID: String,
        color: String,
        location: String? = nil,
        notes: String? = nil,
        url: String? = nil,
        status: AttendanceStatus = .accepted,
        recurring: Bool = false
    ) -> CalendarEvent {
        CalendarEvent(
            id: id,
            eventIdentifier: id,
            title: title,
            start: span.0,
            end: span.1,
            isAllDay: false,
            calendarID: calendarID,
            calendarColorHex: color,
            location: location,
            notes: notes,
            url: url.flatMap(URL.init(string:)),
            myStatus: status,
            hasAttendees: status != .notInvited,
            isRecurring: recurring
        )
    }
}
