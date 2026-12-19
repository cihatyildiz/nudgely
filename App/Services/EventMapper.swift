import CoreGraphics
import EventKit
import Foundation
import NudgelyCore

enum EventMapper {
    static func event(_ event: EKEvent) -> CalendarEvent {
        let external = event.calendarItemExternalIdentifier ?? ""
        let fallback = event.eventIdentifier ?? external
        let key = external.isEmpty ? fallback : external
        return CalendarEvent(
            id: OccurrenceID.make(externalIdentifier: key, start: event.startDate),
            eventIdentifier: event.eventIdentifier ?? key,
            title: event.title ?? "Untitled",
            start: event.startDate,
            end: event.endDate,
            isAllDay: event.isAllDay,
            calendarID: event.calendar?.calendarIdentifier ?? "",
            calendarColorHex: ColorHex.from(event.calendar?.cgColor),
            location: event.location.nilIfBlank,
            notes: event.notes.nilIfBlank,
            url: event.url,
            myStatus: status(of: event),
            hasAttendees: !(event.attendees ?? []).isEmpty,
            isRecurring: event.hasRecurrenceRules
        )
    }

    static func calendar(_ calendar: EKCalendar) -> CalendarInfo {
        CalendarInfo(
            id: calendar.calendarIdentifier,
            title: calendar.title,
            colorHex: ColorHex.from(calendar.cgColor),
            sourceTitle: calendar.source.title,
            allowsModifications: calendar.allowsContentModifications
        )
    }

    static func reminder(_ reminder: EKReminder) -> ReminderItem {
        let external = reminder.calendarItemExternalIdentifier ?? ""
        let fallback = reminder.calendarItemIdentifier
        return ReminderItem(
            id: external.isEmpty ? fallback : external,
            title: reminder.title ?? "Untitled",
            due: dueDate(reminder.dueDateComponents),
            hasDueTime: reminder.dueDateComponents?.hour != nil,
            isCompleted: reminder.isCompleted,
            listID: reminder.calendar?.calendarIdentifier ?? "",
            listColorHex: ColorHex.from(reminder.calendar?.cgColor)
        )
    }

    static func status(of event: EKEvent) -> AttendanceStatus {
        guard let me = event.attendees?.first(where: \.isCurrentUser) else { return .notInvited }
        switch me.participantStatus {
        case .accepted: return .accepted
        case .tentative: return .tentative
        case .declined: return .declined
        case .pending, .unknown, .delegated, .completed, .inProcess: return .pending
        @unknown default: return .pending
        }
    }

    private static func dueDate(_ components: DateComponents?) -> Date? {
        guard let components else { return nil }
        if let date = components.date { return date }
        return Calendar.current.date(from: components)
    }
}

enum ColorHex {
    static func from(_ color: CGColor?) -> String {
        guard let color,
              let converted = color.converted(to: CGColorSpaceCreateDeviceRGB(), intent: .defaultIntent, options: nil),
              let components = converted.components, components.count >= 3 else {
            return "8E8E93"
        }
        let red = Int((components[0] * 255).rounded())
        let green = Int((components[1] * 255).rounded())
        let blue = Int((components[2] * 255).rounded())
        return String(format: "%02X%02X%02X", red, green, blue)
    }
}

private extension String? {
    var nilIfBlank: String? {
        guard let self, !self.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        return self
    }
}
