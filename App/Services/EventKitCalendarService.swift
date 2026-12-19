import AppKit
import EventKit
import Foundation
import NudgelyCore

@MainActor
final class EventKitCalendarService: CalendarService {
    nonisolated(unsafe) private let store = EKEventStore()
    private let queue = DispatchQueue(label: "nudgely.eventkit")
    private var tokens: [NSObjectProtocol] = []
    private var workspaceTokens: [NSObjectProtocol] = []

    private(set) var eventAccess: CalendarAccess = .notDetermined
    private(set) var reminderAccess: CalendarAccess = .notDetermined
    var changeHandler: (@MainActor () -> Void)?

    init() {
        refreshAccess()
        let token = NotificationCenter.default.addObserver(
            forName: .EKEventStoreChanged,
            object: store,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.changeHandler?() }
        }
        tokens.append(token)
        let wake = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.changeHandler?() }
        }
        workspaceTokens.append(wake)
    }

    deinit {
        tokens.forEach(NotificationCenter.default.removeObserver)
        workspaceTokens.forEach(NSWorkspace.shared.notificationCenter.removeObserver)
    }

    func refreshAccess() {
        eventAccess = Self.map(EKEventStore.authorizationStatus(for: .event))
        reminderAccess = Self.map(EKEventStore.authorizationStatus(for: .reminder))
    }

    func requestEventAccess() async -> Bool {
        let granted = await withCheckedContinuation { continuation in
            store.requestFullAccessToEvents { granted, _ in
                continuation.resume(returning: granted)
            }
        }
        refreshAccess()
        return granted
    }

    func requestReminderAccess() async -> Bool {
        let granted = await withCheckedContinuation { continuation in
            store.requestFullAccessToReminders { granted, _ in
                continuation.resume(returning: granted)
            }
        }
        refreshAccess()
        return granted
    }

    func calendars() -> [CalendarInfo] {
        sync { store.calendars(for: .event).map(EventMapper.calendar) }
    }

    func reminderLists() -> [CalendarInfo] {
        sync { store.calendars(for: .reminder).map(EventMapper.calendar) }
    }

    func events(in interval: DateInterval) async -> [CalendarEvent] {
        await withCheckedContinuation { continuation in
            queue.async {
                let predicate = self.store.predicateForEvents(withStart: interval.start, end: interval.end, calendars: nil)
                let mapped = self.store.events(matching: predicate).map(EventMapper.event)
                continuation.resume(returning: mapped)
            }
        }
    }

    @discardableResult
    func createEvent(_ draft: NewEventDraft) throws -> String {
        try sync {
            let calendar = try resolveCalendar(id: draft.calendarID, entity: .event)
            let event = EKEvent(eventStore: store)
            event.calendar = calendar
            event.title = draft.title
            event.startDate = draft.start
            // EventKit stores an all-day event's end inside its last day. Ending at the next
            // midnight can turn a one-day event into two.
            if draft.isAllDay, draft.end > draft.start,
               Calendar.current.startOfDay(for: draft.end) == draft.end {
                event.endDate = draft.end.addingTimeInterval(-1)
            } else {
                event.endDate = draft.end
            }
            event.isAllDay = draft.isAllDay
            event.location = draft.location
            event.notes = draft.notes
            if let rule = recurrenceRule(draft.recurrence) {
                event.recurrenceRules = [rule]
            }
            try store.save(event, span: .thisEvent)
            return EventMapper.event(event).id
        }
    }

    func defaultEventCalendarID() -> String? {
        store.defaultCalendarForNewEvents?.calendarIdentifier
    }

    func deleteEvent(id: String, calendarID: String) throws {
        try sync {
            let event = try findEvent(id: id, calendarID: calendarID)
            try store.remove(event, span: .thisEvent)
        }
    }

    func updateEvent(id: String, calendarID: String, edit: EventEdit, futureEvents: Bool) throws -> String {
        try sync {
            let event = try findEvent(id: id, calendarID: calendarID)
            guard event.calendar?.allowsContentModifications != false else { throw CalendarServiceError.readOnly }
            if edit.calendarID != event.calendar?.calendarIdentifier {
                event.calendar = try resolveCalendar(id: edit.calendarID, entity: .event)
            }
            event.title = edit.title
            event.isAllDay = edit.isAllDay
            event.startDate = edit.start
            // Same rule as creating: an all-day event ends inside its last day.
            if edit.isAllDay, edit.end > edit.start, Calendar.current.startOfDay(for: edit.end) == edit.end {
                event.endDate = edit.end.addingTimeInterval(-1)
            } else {
                event.endDate = edit.end
            }
            event.location = edit.location
            event.notes = edit.notes
            try store.save(event, span: futureEvents && event.hasRecurrenceRules ? .futureEvents : .thisEvent)
            return EventMapper.event(event).id
        }
    }

    /// The occurrence with this id, preferring the copy on `calendarID` when an invite sits on two calendars.
    private func findEvent(id: String, calendarID: String) throws -> EKEvent {
        guard let start = OccurrenceID.start(from: id) else { throw CalendarServiceError.notFound }
        let predicate = store.predicateForEvents(
            withStart: start.addingTimeInterval(-3600),
            end: start.addingTimeInterval(3600),
            calendars: nil
        )
        let matches = store.events(matching: predicate).filter { EventMapper.event($0).id == id }
        guard let event = matches.first(where: { $0.calendar?.calendarIdentifier == calendarID }) ?? matches.first else {
            throw CalendarServiceError.notFound
        }
        return event
    }

    func openInCalendarApp(eventIdentifier: String) {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        let encoded = eventIdentifier.addingPercentEncoding(withAllowedCharacters: allowed) ?? eventIdentifier
        // Calendar.app on this OS matches ical://ekevent/<id>?method=show&options=more.
        let primary = "ical://ekevent/\(encoded)?method=show&options=more"
        if let url = URL(string: primary), NSWorkspace.shared.open(url) {
            return
        }
        if let fallback = URL(string: "ical://") {
            NSWorkspace.shared.open(fallback)
        }
    }

    func reminders() async -> [ReminderItem] {
        let predicate = sync {
            store.predicateForIncompleteReminders(withDueDateStarting: nil, ending: nil, calendars: nil)
        }
        return await withCheckedContinuation { continuation in
            store.fetchReminders(matching: predicate) { reminders in
                continuation.resume(returning: (reminders ?? []).map(EventMapper.reminder))
            }
        }
    }

    func completeReminder(id: String, completed: Bool) throws {
        try sync {
            guard let reminder = findReminder(id: id) else { throw CalendarServiceError.notFound }
            reminder.isCompleted = completed
            try store.save(reminder, commit: true)
        }
    }

    func createReminder(_ draft: NewReminderDraft) throws {
        try sync {
            let list = try resolveCalendar(id: draft.listID, entity: .reminder)
            let reminder = EKReminder(eventStore: store)
            reminder.calendar = list
            reminder.title = draft.title
            if let due = draft.due {
                let units: Set<Calendar.Component> = draft.timeSpecified
                    ? [.year, .month, .day, .hour, .minute]
                    : [.year, .month, .day]
                reminder.dueDateComponents = Calendar.current.dateComponents(units, from: due)
            }
            try store.save(reminder, commit: true)
        }
    }

    private func resolveCalendar(id: String?, entity: EKEntityType) throws -> EKCalendar {
        if let id, let calendar = store.calendars(for: entity).first(where: { $0.calendarIdentifier == id }) {
            guard calendar.allowsContentModifications else { throw CalendarServiceError.readOnly }
            return calendar
        }
        let fallback: EKCalendar?
        if entity == .event {
            fallback = store.defaultCalendarForNewEvents
        } else {
            fallback = store.defaultCalendarForNewReminders()
        }
        guard let fallback else { throw CalendarServiceError.missingCalendar }
        guard fallback.allowsContentModifications else { throw CalendarServiceError.readOnly }
        return fallback
    }

    private func findReminder(id: String) -> EKReminder? {
        let items = store.calendarItems(withExternalIdentifier: id)
        if let reminder = items.compactMap({ $0 as? EKReminder }).first {
            return reminder
        }
        return store.calendarItem(withIdentifier: id) as? EKReminder
    }

    private func recurrenceRule(_ recurrence: QuickAddRecurrence?) -> EKRecurrenceRule? {
        switch recurrence {
        case nil:
            return nil
        case .daily:
            return EKRecurrenceRule(recurrenceWith: .daily, interval: 1, end: nil)
        case .weekly:
            return EKRecurrenceRule(recurrenceWith: .weekly, interval: 1, end: nil)
        case .monthly:
            return EKRecurrenceRule(recurrenceWith: .monthly, interval: 1, end: nil)
        case .weekdays:
            let days = [EKWeekday.monday, .tuesday, .wednesday, .thursday, .friday].map { EKRecurrenceDayOfWeek($0) }
            return weekly(days)
        case .weeklyOn(let weekday):
            guard let day = EKWeekday(rawValue: weekday) else { return nil }
            return weekly([EKRecurrenceDayOfWeek(day)])
        }
    }

    private func weekly(_ days: [EKRecurrenceDayOfWeek]) -> EKRecurrenceRule {
        EKRecurrenceRule(
            recurrenceWith: .weekly,
            interval: 1,
            daysOfTheWeek: days,
            daysOfTheMonth: nil,
            monthsOfTheYear: nil,
            weeksOfTheYear: nil,
            daysOfTheYear: nil,
            setPositions: nil,
            end: nil
        )
    }

    private func sync<T>(_ work: () throws -> T) rethrows -> T {
        try queue.sync(execute: work)
    }

    private static func map(_ status: EKAuthorizationStatus) -> CalendarAccess {
        switch status {
        case .notDetermined: return .notDetermined
        case .restricted: return .restricted
        case .denied: return .denied
        case .fullAccess: return .fullAccess
        case .writeOnly: return .denied
        case .authorized: return .fullAccess
        @unknown default: return .denied
        }
    }
}
