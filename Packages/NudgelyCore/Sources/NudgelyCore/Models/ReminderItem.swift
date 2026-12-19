import Foundation

public struct ReminderItem: Identifiable, Hashable, Sendable {
    public let id: String
    public var title: String
    public var due: Date?
    /// False when the reminder has a due date but no time ("today", not "today at 6 pm").
    /// `due` is then the start of that day.
    public var hasDueTime: Bool
    public var isCompleted: Bool
    public var listID: String
    public var listColorHex: String

    public init(
        id: String,
        title: String,
        due: Date?,
        hasDueTime: Bool = true,
        isCompleted: Bool,
        listID: String,
        listColorHex: String
    ) {
        self.id = id
        self.title = title
        self.due = due
        self.hasDueTime = hasDueTime
        self.isCompleted = isCompleted
        self.listID = listID
        self.listColorHex = listColorHex
    }
}
