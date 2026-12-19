import Foundation

public enum NudgeKind: String, Equatable, Sendable {
    /// "Wrap up: Standup in 5 min." Before meetings you don't travel to.
    case wrapUp
    /// "Leave in 5 min for Lunch." Five minutes before you need to leave.
    case leaveSoon
    /// "Leave now for Lunch."
    case leaveNow
}

public struct ScheduledNudge: Equatable, Sendable {
    public var eventID: String
    public var kind: NudgeKind
    public var fireDate: Date

    /// The key used in `HandledAlertLog`, so each nudge shows once per occurrence.
    public var key: String { "\(kind.rawValue):\(eventID)" }
}

public struct NudgeSettings: Equatable, Sendable {
    public var wrapUp: Bool
    public var wrapUpLead: TimeInterval
    public var excludedCalendarIDs: Set<String>
    /// Travel minutes per series (`CalendarEvent.eventIdentifier`).
    public var travelMinutes: [String: Int]

    public init(wrapUp: Bool, wrapUpLead: TimeInterval = 5 * 60, excludedCalendarIDs: Set<String> = [], travelMinutes: [String: Int] = [:]) {
        self.wrapUp = wrapUp
        self.wrapUpLead = wrapUpLead
        self.excludedCalendarIDs = excludedCalendarIDs
        self.travelMinutes = travelMinutes
    }
}

/// Gentle heads-ups before meetings, in addition to the meeting alert itself.
///
/// - Meetings with travel time get "leave in 5 min" and "leave now" instead of "wrap up".
/// - A nudge whose moment has passed still fires right away while it's useful: wrap-up until a
///   minute before the meeting (the meeting alert takes over then), "leave in 5" until it's time
///   to leave, "leave now" until the meeting starts. Past that it's dropped, so opening the app
///   or waking the Mac never fires a pile of stale nudges.
public enum NudgeScheduler {
    public static func schedule(
        events: [CalendarEvent],
        now: Date,
        settings: NudgeSettings,
        handled: Set<String>
    ) -> [ScheduledNudge] {
        let horizon = now.addingTimeInterval(24 * 3600)
        var nudges: [ScheduledNudge] = []
        for event in events {
            guard !event.isAllDay, event.myStatus != .declined, event.start > now, event.start < horizon,
                  !settings.excludedCalendarIDs.contains(event.calendarID) else { continue }
            let travel = TimeInterval((settings.travelMinutes[event.eventIdentifier] ?? 0) * 60)
            // (kind, when it's due, until when it's still worth showing)
            var candidates: [(NudgeKind, Date, Date)] = []
            if travel > 0 {
                let leave = event.start.addingTimeInterval(-travel)
                candidates.append((.leaveSoon, leave.addingTimeInterval(-5 * 60), leave))
                candidates.append((.leaveNow, leave, event.start))
            } else if settings.wrapUp {
                candidates.append((.wrapUp, event.start.addingTimeInterval(-settings.wrapUpLead), event.start.addingTimeInterval(-60)))
            }
            for (kind, fire, deadline) in candidates where now < deadline {
                let nudge = ScheduledNudge(eventID: event.id, kind: kind, fireDate: max(fire, now))
                if !handled.contains(nudge.key) { nudges.append(nudge) }
            }
        }
        return nudges.sorted { $0.fireDate < $1.fireDate }
    }

    /// The nudge's words, e.g. "Wrap up · Standup in 5 min".
    public static func message(for kind: NudgeKind, title: String, minutes: Int) -> String {
        switch kind {
        case .wrapUp: return "Wrap up · \(title) in \(minutes) min"
        case .leaveSoon: return "Leave in 5 min for \(title)"
        case .leaveNow: return "Time to leave for \(title)"
        }
    }
}
