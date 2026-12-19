import Foundation

public enum MeetingService: Hashable, Sendable {
    case zoom
    case googleMeet
    case teams
    case webex
    case other(host: String)
}

public struct MeetingLink: Hashable, Sendable {
    public var service: MeetingService
    public var url: URL

    public init(service: MeetingService, url: URL) {
        self.service = service
        self.url = url
    }
}
