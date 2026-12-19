import Foundation

public struct AlertScheduleSettings: Equatable, Sendable {
    public var enabled: Bool
    public var lead: TimeInterval
    public var linksOnly: Bool
    public var excludedCalendarIDs: Set<String>

    public init(enabled: Bool, lead: TimeInterval, linksOnly: Bool, excludedCalendarIDs: Set<String>) {
        self.enabled = enabled
        self.lead = lead
        self.linksOnly = linksOnly
        self.excludedCalendarIDs = excludedCalendarIDs
    }
}

public struct SnoozeRequest: Equatable, Sendable {
    public var eventID: String
    public var until: Date

    public init(eventID: String, until: Date) {
        self.eventID = eventID
        self.until = until
    }
}

public struct ScheduledAlert: Equatable, Sendable, Identifiable {
    public var eventID: String
    public var fireDate: Date
    public var id: String { eventID }

    public init(eventID: String, fireDate: Date) {
        self.eventID = eventID
        self.fireDate = fireDate
    }
}

public enum AlertScheduler {
    public static func schedule(
        events: [CalendarEvent],
        now: Date,
        settings: AlertScheduleSettings,
        alreadyHandled: Set<String>,
        snoozes: [SnoozeRequest] = [],
        extraDomains: [String] = []
    ) -> [ScheduledAlert] {
        guard settings.enabled else { return [] }
        let snoozeByID = Dictionary(uniqueKeysWithValues: snoozes.map { ($0.eventID, $0.until) })
        var alerts: [ScheduledAlert] = []
        for event in events {
            guard !event.isAllDay, event.myStatus != .declined else { continue }
            guard !settings.excludedCalendarIDs.contains(event.calendarID) else { continue }
            guard !alreadyHandled.contains(event.id) else { continue }
            if settings.linksOnly {
                let links = MeetingLinkDetector.detect(
                    url: event.url,
                    location: event.location,
                    notes: event.notes,
                    extraDomains: extraDomains
                )
                guard links.primary != nil else { continue }
            }
            if let until = snoozeByID[event.id], until > now {
                alerts.append(ScheduledAlert(eventID: event.id, fireDate: until))
                continue
            }
            guard event.start > now else { continue }
            let leadFire = event.start.addingTimeInterval(-settings.lead)
            let fire = leadFire < now ? now : leadFire
            alerts.append(ScheduledAlert(eventID: event.id, fireDate: fire))
        }
        return alerts.sorted { $0.fireDate < $1.fireDate }
    }
}
