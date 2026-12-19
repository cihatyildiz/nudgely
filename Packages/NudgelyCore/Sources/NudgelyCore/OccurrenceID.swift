import Foundation

public enum OccurrenceID {
    /// Occurrence identity is the external identifier plus the start timestamp, not `eventIdentifier`.
    public static func make(externalIdentifier: String, start: Date) -> String {
        let seconds = Int(start.timeIntervalSince1970.rounded())
        return "\(externalIdentifier)|\(seconds)"
    }

    public static func start(from id: String) -> Date? {
        guard let bar = id.lastIndex(of: "|") else { return nil }
        let raw = id[id.index(after: bar)...]
        guard let seconds = TimeInterval(raw) else { return nil }
        return Date(timeIntervalSince1970: seconds)
    }
}
