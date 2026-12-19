import Foundation

/// Timed meetings that clash with another meeting, such as 10:00–11:00 and 10:30–11:30.
/// Back-to-back meetings (one ends as the next starts) don't overlap.
public enum EventOverlaps {
    public static func ids(in events: [CalendarEvent]) -> Set<String> {
        let timed = events
            .filter { !$0.isAllDay && $0.myStatus != .declined && $0.end > $0.start }
            .sorted { $0.start < $1.start }
        var clashing: Set<String> = []
        for (index, event) in timed.enumerated() {
            for other in timed[(index + 1)...] {
                if other.start >= event.end { break }
                clashing.insert(event.id)
                clashing.insert(other.id)
            }
        }
        return clashing
    }
}
