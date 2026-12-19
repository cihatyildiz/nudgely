public enum AttendanceStatus: Hashable, Sendable {
    case accepted
    case tentative
    case declined
    case pending
    /// Organizer, or an event with no invitees.
    case notInvited
}
