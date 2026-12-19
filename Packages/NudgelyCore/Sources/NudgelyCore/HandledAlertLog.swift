import Foundation

/// Meeting alerts that were already shown or dismissed, by occurrence id.
///
/// Each entry is kept until its meeting is over (plus a margin), not until the
/// calendar day changes. A day-based log forgets a 23:55 alert for a 00:05 meeting
/// at midnight and shows it a second time.
public struct HandledAlertLog: Codable, Equatable, Sendable {
    /// How long an entry outlives the end of its meeting.
    public static let margin: TimeInterval = 60 * 60

    public private(set) var expiries: [String: Date]

    public init(expiries: [String: Date] = [:]) {
        self.expiries = expiries
    }

    public mutating func record(_ eventID: String, eventEnd: Date) {
        expiries[eventID] = eventEnd.addingTimeInterval(Self.margin)
    }

    public mutating func forget(_ eventID: String) {
        expiries[eventID] = nil
    }

    /// Drops entries whose meeting is long over. Returns true when something was removed.
    @discardableResult
    public mutating func prune(now: Date) -> Bool {
        let before = expiries.count
        expiries = expiries.filter { $0.value > now }
        return expiries.count != before
    }

    public func contains(_ eventID: String) -> Bool {
        expiries[eventID] != nil
    }

    public var ids: Set<String> {
        Set(expiries.keys)
    }
}
