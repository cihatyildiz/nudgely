public struct CalendarInfo: Identifiable, Hashable, Sendable {
    public let id: String
    public var title: String
    public var colorHex: String
    public var sourceTitle: String
    public var allowsModifications: Bool

    public init(
        id: String,
        title: String,
        colorHex: String,
        sourceTitle: String,
        allowsModifications: Bool
    ) {
        self.id = id
        self.title = title
        self.colorHex = colorHex
        self.sourceTitle = sourceTitle
        self.allowsModifications = allowsModifications
    }
}
